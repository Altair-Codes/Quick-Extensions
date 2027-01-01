import AppKit
import Darwin
import FinderSync
import Foundation
import Observation
import ServiceManagement

enum SettingsSection: String, CaseIterable, Identifiable {
    case overview
    case actions
    case templates
    case folders
    case icons
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "概览"
        case .actions: return "右键动作"
        case .templates: return "新建模板"
        case .folders: return "目录直达"
        case .icons: return "图标工坊"
        case .settings: return "设置"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .actions: return "cursorarrow.click.2"
        case .templates: return "doc.badge.plus"
        case .folders: return "folder"
        case .icons: return "sparkles.rectangle.stack"
        case .settings: return "gearshape"
        }
    }
}

@MainActor
@Observable
final class FrostClickAppState {
    var selectedSection: SettingsSection = .overview
    var showInDock: Bool
    var showMenuBarIcon: Bool
    var settings: FrostClickSettings
    var extensionEnabled: Bool?
    var quickZipInstalled: Bool = false
    var quickZipAppPath: String?
    var quickNoteInstalled: Bool = false
    var quickNoteAppPath: String?
    var containerResolution: SharedContainerResolution = .unavailable(reason: "未检测")
    var rustVersionText: String = "读取中…"
    var memoryFootprintMB: Double = 0
    var extensionMemoryFootprintMB: Double?
    var extensionPID: Int32?
    var lastStatusMessage: String = "已就绪"
    var lastErrorMessage: String?
    var fileInfoItems: [FileInfoItemDetails] = []
    var serviceReceivedURLs: [URL] = []
    var healthReport: HealthDiagnosticsReport = HealthDiagnosticsReport(items: [])
    var healthFeedbackByKind: [HealthCheckKind: String] = [:]
    var isRunningHealthRepair: Bool = false

    @ObservationIgnored
    let store: SharedContainerStore
    @ObservationIgnored
    let bookmarkManager: ScopeBookmarkManager
    @ObservationIgnored
    private let diagnosticsEngine: HealthDiagnosticsEngine
    @ObservationIgnored
    private let queue: RequestHandoffQueue
    @ObservationIgnored
    private let executor: ActionExecutionEngine
    @ObservationIgnored
    private var notificationObserver: NSObjectProtocol?
    @ObservationIgnored
    private let requestsWatcher = RequestsDirectoryWatcher()
    @ObservationIgnored
    var onOpenFileInfoWindow: (() -> Void)?
    @ObservationIgnored
    var onOpenSettingsWindow: (() -> Void)?
    @ObservationIgnored
    var onOpenQuickActionWindow: (() -> Void)?
    @ObservationIgnored
    private var isPersistingSettings = false

    init() {
        let store = SharedContainerStore()
        _ = store.migrateLegacyFrostClickDataIfNeeded()
        let rawLoaded = store.readSettings()
        let migrated = (rawLoaded ?? .defaultSettings()).migratedToCurrentSchema()
        let didMigrate = (rawLoaded != nil && rawLoaded != migrated)
        self.store = store
        let bookmarkManager = ScopeBookmarkManager()
        self.bookmarkManager = bookmarkManager
        self.diagnosticsEngine = HealthDiagnosticsEngine(store: store, bookmarkManager: bookmarkManager)
        self.queue = RequestHandoffQueue(store: store)
        self.executor = ActionExecutionEngine(store: store)
        self.settings = migrated
        self.showInDock = migrated.general.showInDock
        self.showMenuBarIcon = migrated.general.showMenuBarIcon

        loadRustVersion()
        sampleMemoryFootprint()
        refreshHealthDiagnostics(forceContainerProbe: false)

        // Run container initialization, icon cache baking, stale file cleanup, and pending handoff asynchronously
        // so launch never blocks the main thread.
        Task { @MainActor [weak self] in
            guard let self else { return }
            if didMigrate || !FileManager.default.fileExists(atPath: (try? self.store.settingsFileURL().path) ?? "") {
                self.persistSettings(bumpRevision: false)
            } else {
                MenuIconCacheBaker.bakeAllAsync(for: self.settings, store: self.store)
            }
            _ = self.store.sweepStaleTempFiles()
            _ = self.queue.sweepExpiredRequests()
            self.startRequestsDirectoryWatcher()
            self.consumePendingQueue()
            self.refreshIntegrationStatus(forceContainerProbe: false)
        }

        executor.onOpenSettings = { [weak self] in
            self?.onOpenSettingsWindow?()
        }
        executor.onShowFileInfo = { [weak self] details in
            self?.fileInfoItems = details
            self?.onOpenFileInfoWindow?()
        }
        executor.onAddFavoritePath = { [weak self] rawPath in
            self?.addFavorite(rawPath: rawPath)
        }
        executor.onQuickZipAppPathUpdated = { [weak self] appPath in
            self?.updateQuickZipCustomAppPath(appPath)
        }
        executor.onDisableQuickZipLinkage = { [weak self] in
            self?.setQuickZipLinkageEnabled(false)
        }
        executor.onQuickNoteAppPathUpdated = { [weak self] appPath in
            self?.updateQuickNoteCustomAppPath(appPath)
        }
        executor.onDisableQuickNoteLinkage = { [weak self] in
            self?.setQuickNoteLinkageEnabled(false)
        }
        executor.onStatusUpdate = { [weak self] msg, isErr in
            if isErr {
                self?.lastErrorMessage = msg
            } else {
                self?.lastStatusMessage = msg
                self?.lastErrorMessage = nil
            }
        }

        notificationObserver = DistributedNotificationCenter.default().addObserver(
            forName: FrostClickConstants.handoffRequestedNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let reqId = note.object as? String
            Task { @MainActor in
                if let reqId {
                    self?.processRequest(id: reqId)
                } else {
                    self?.consumePendingQueue()
                }
            }
        }
    }

    func loadRustVersion() {
        switch FrostClickFFIBridge.version() {
        case let .success(v):
            rustVersionText = "frostclick-ffi v\(v.crateVersion) · ABI \(v.abiVersion) · Schema \(v.coreSchemaVersion)"
        case let .failure(err):
            rustVersionText = "FFI 错误：\(err.code)"
        }
    }

    func refreshIntegrationStatus(forceContainerProbe: Bool = true) {
        let simulatedDisabled = diagnosticsEngine.activeSimulation == .extensionDisabled
        extensionEnabled = simulatedDisabled ? false : FIFinderSyncController.isExtensionEnabled
        containerResolution = store.resolveContainer(forceRefresh: forceContainerProbe)
        let customPath = settings.toolbox.items.first(where: { $0.kind == .quickZipArchive })?.appPath
        let detected = QuickZipLinkageHelper.locateQuickZipAppURL(customPath: customPath)
        quickZipInstalled = (detected != nil)
        quickZipAppPath = detected?.path

        let noteCustomPath = settings.toolbox.items.first(where: { $0.kind == .quickNoteEditor })?.appPath
        let detectedNote = QuickNoteLinkageHelper.locateQuickNoteAppURL(customPath: noteCustomPath)
        quickNoteInstalled = (detectedNote != nil)
        quickNoteAppPath = detectedNote?.path
        sampleMemoryFootprint()
        refreshHealthDiagnostics(forceContainerProbe: false)
    }

    func refreshHealthDiagnostics(forceContainerProbe: Bool = true) {
        if forceContainerProbe {
            containerResolution = store.resolveContainer(forceRefresh: true)
            let simulatedDisabled = diagnosticsEngine.activeSimulation == .extensionDisabled
            extensionEnabled = simulatedDisabled ? false : FIFinderSyncController.isExtensionEnabled
            sampleMemoryFootprint()
        }
        healthReport = diagnosticsEngine.evaluate(
            settings: settings,
            extensionMemoryMB: extensionMemoryFootprintMB,
            forceContainerProbe: false,
            previousFeedback: healthFeedbackByKind
        )
    }

    func performHealthRepairAction(_ action: HealthRepairActionKind) {
        guard !isRunningHealthRepair else { return }
        isRunningHealthRepair = true
        defer { isRunningHealthRepair = false }

        switch action {
        case .openExtensionSettings:
            if diagnosticsEngine.activeSimulation == .extensionDisabled {
                diagnosticsEngine.clearSimulationIfMatching(.extensionDisabled)
                let msg = "已修复访达扩展状态，复检通过。"
                healthFeedbackByKind[.finderExtension] = msg
                lastStatusMessage = msg
            } else {
                openExtensionSettings()
                let msg = "已打开系统扩展设置，请在「访达扩展」勾选「快捷扩展」后点击复检。"
                healthFeedbackByKind[.finderExtension] = msg
                lastStatusMessage = msg
            }
            refreshIntegrationStatus(forceContainerProbe: false)

        case .recheckExtension:
            if diagnosticsEngine.activeSimulation == .extensionDisabled {
                diagnosticsEngine.clearSimulationIfMatching(.extensionDisabled)
            }
            refreshIntegrationStatus(forceContainerProbe: true)
            let msg = extensionEnabled == true
                ? "复检通过：Finder 扩展已启用。"
                : "复检完成：系统尚未启用「快捷扩展」，请确认已在访达扩展中勾选。"
            healthFeedbackByKind[.finderExtension] = msg
            refreshHealthDiagnostics(forceContainerProbe: false)
            lastStatusMessage = msg

        case .rebuildContainerAndCache:
            switch diagnosticsEngine.repairSharedContainerAndCache(settings: settings) {
            case let .success(msg):
                healthFeedbackByKind[.sharedContainerAndCache] = msg
                lastStatusMessage = msg
            case let .failure(err):
                let msg = "重建共享目录与缓存失败：\(err.localizedDescription)"
                healthFeedbackByKind[.sharedContainerAndCache] = msg
                lastErrorMessage = msg
            }
            refreshIntegrationStatus(forceContainerProbe: true)

        case .repairBookmarksAndFolders:
            var updated = settings
            let msg = diagnosticsEngine.repairBookmarksAndFolders(settings: &updated)
            if updated != settings {
                settings = updated
                persistSettings()
            }
            healthFeedbackByKind[.bookmarksAndFolders] = msg
            lastStatusMessage = msg
            refreshHealthDiagnostics(forceContainerProbe: false)

        case .reauthorizeFolder:
            if let result = bookmarkManager.pickAuthorizedFolder() {
                switch result {
                case let .success(entry):
                    diagnosticsEngine.clearSimulationIfMatching(.brokenFolders)
                    let msg = "已重新授权目录「\(entry.displayName)」。"
                    healthFeedbackByKind[.bookmarksAndFolders] = msg
                    lastStatusMessage = msg
                case let .failure(err):
                    let msg = err.messageZh
                    healthFeedbackByKind[.bookmarksAndFolders] = msg
                    lastErrorMessage = msg
                }
            }
            refreshHealthDiagnostics(forceContainerProbe: false)

        case .locateQuickNote:
            diagnosticsEngine.clearSimulationIfMatching(.companionMissing)
            locateQuickNoteAppInteractively()
            if quickNoteInstalled {
                healthFeedbackByKind[.companionLinkage] = "已重新定位并关联 QuickNote。"
            }
            refreshHealthDiagnostics(forceContainerProbe: false)

        case .disableQuickNoteLinkage:
            diagnosticsEngine.clearSimulationIfMatching(.companionMissing)
            setQuickNoteLinkageEnabled(false)
            let msg = "已关闭 QuickNote 联动，安装后可随时在「右键动作」重新开启。"
            healthFeedbackByKind[.companionLinkage] = msg
            lastStatusMessage = msg
            refreshIntegrationStatus(forceContainerProbe: false)

        case .downloadQuickNote:
            openQuickNoteDownloadPage()
            healthFeedbackByKind[.companionLinkage] = "已打开 QuickNote 官方下载页。"
            refreshHealthDiagnostics(forceContainerProbe: false)

        case .locateQuickZip:
            diagnosticsEngine.clearSimulationIfMatching(.companionMissing)
            locateQuickZipAppInteractively()
            if quickZipInstalled {
                healthFeedbackByKind[.companionLinkage] = "已重新定位并关联 QuickZip。"
            }
            refreshHealthDiagnostics(forceContainerProbe: false)

        case .disableQuickZipLinkage:
            diagnosticsEngine.clearSimulationIfMatching(.companionMissing)
            setQuickZipLinkageEnabled(false)
            let msg = "已关闭 QuickZip 联动，安装后可随时在「右键动作」重新开启。"
            healthFeedbackByKind[.companionLinkage] = msg
            lastStatusMessage = msg
            refreshIntegrationStatus(forceContainerProbe: false)

        case .downloadQuickZip:
            openQuickZipDownloadPage()
            healthFeedbackByKind[.companionLinkage] = "已打开 QuickZip 官方下载页。"
            refreshHealthDiagnostics(forceContainerProbe: false)
        }
    }

    func repairAllHealthIssues() {
        guard !isRunningHealthRepair else { return }
        isRunningHealthRepair = true
        defer { isRunningHealthRepair = false }

        let currentReport = diagnosticsEngine.evaluate(
            settings: settings,
            extensionMemoryMB: extensionMemoryFootprintMB,
            forceContainerProbe: true,
            previousFeedback: healthFeedbackByKind
        )
        guard !currentReport.isAllHealthy else {
            healthReport = currentReport
            lastStatusMessage = "全部 4 项健康检查均已正常。"
            return
        }

        var updated = settings
        let outcome = diagnosticsEngine.repairAll(
            settings: &updated,
            report: currentReport,
            openExtensionSettings: { [weak self] in
                self?.openExtensionSettings()
            }
        )
        if updated != settings {
            settings = updated
            persistSettings()
        }
        for (kind, msg) in outcome.feedbackByKind {
            healthFeedbackByKind[kind] = msg
        }

        refreshIntegrationStatus(forceContainerProbe: true)

        if healthReport.isAllHealthy {
            lastStatusMessage = "一键修复完成，全部 \(healthReport.items.count) 项健康检查已恢复正常。"
        } else if let first = outcome.messages.first {
            lastStatusMessage = first
        }
    }

    func openQuickZipDownloadPage() {
        if let url = URL(string: FrostClickConstants.quickZipReleasesURL) {
            NSWorkspace.shared.open(url)
        }
        lastStatusMessage = "已打开快捷压缩官方下载页。"
    }

    func openQuickZipApp() {
        let customPath = settings.toolbox.items.first(where: { $0.kind == .quickZipArchive })?.appPath
        guard let appURL = QuickZipLinkageHelper.locateQuickZipAppURL(customPath: customPath) else {
            executor.presentQuickZipInstallGuide()
            return
        }
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, err in
            Task { @MainActor in
                if let err {
                    self?.lastErrorMessage = "打开快捷压缩失败：\(err.localizedDescription)"
                } else {
                    self?.lastStatusMessage = "已打开「快捷压缩」。"
                }
            }
        }
    }

    func locateQuickZipAppInteractively() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "定位 QuickZip.app"
        guard panel.runModal() == .OK, let appURL = panel.url else { return }
        guard Bundle(url: appURL)?.bundleIdentifier == FrostClickConstants.quickZipBundleIdentifier else {
            lastErrorMessage = "所选应用并非快捷压缩（Bundle ID 应为 \(FrostClickConstants.quickZipBundleIdentifier)）。"
            return
        }
        updateQuickZipCustomAppPath(appURL.path)
    }

    func updateQuickZipCustomAppPath(_ appPath: String) {
        if let idx = settings.toolbox.items.firstIndex(where: { $0.kind == .quickZipArchive }) {
            settings.toolbox.items[idx].appPath = appPath
            settings.toolbox.items[idx].enabled = true
        }
        persistSettings()
        refreshIntegrationStatus(forceContainerProbe: false)
        lastStatusMessage = "已关联快捷压缩：\(appPath)"
    }

    func setQuickZipLinkageEnabled(_ enabled: Bool) {
        if let idx = settings.toolbox.items.firstIndex(where: { $0.kind == .quickZipArchive }) {
            settings.toolbox.items[idx].enabled = enabled
            persistSettings()
        }
    }

    func openQuickNoteDownloadPage() {
        if let url = URL(string: FrostClickConstants.quickNoteReleasesURL) {
            NSWorkspace.shared.open(url)
        }
        lastStatusMessage = "已打开快捷笔记官方下载页。"
    }

    func openQuickNoteApp() {
        let customPath = settings.toolbox.items.first(where: { $0.kind == .quickNoteEditor })?.appPath
        guard let appURL = QuickNoteLinkageHelper.locateQuickNoteAppURL(customPath: customPath) else {
            executor.presentQuickNoteInstallGuide()
            return
        }
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, err in
            Task { @MainActor in
                if let err {
                    self?.lastErrorMessage = "打开快捷笔记失败：\(err.localizedDescription)"
                } else {
                    self?.lastStatusMessage = "已打开「快捷笔记」。"
                }
            }
        }
    }

    func locateQuickNoteAppInteractively() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "定位 QuickNote.app"
        guard panel.runModal() == .OK, let appURL = panel.url else { return }
        guard Bundle(url: appURL)?.bundleIdentifier == FrostClickConstants.quickNoteBundleIdentifier else {
            lastErrorMessage = "所选应用并非快捷笔记（Bundle ID 应为 \(FrostClickConstants.quickNoteBundleIdentifier)）。"
            return
        }
        updateQuickNoteCustomAppPath(appURL.path)
    }

    func updateQuickNoteCustomAppPath(_ appPath: String) {
        if let idx = settings.toolbox.items.firstIndex(where: { $0.kind == .quickNoteEditor }) {
            settings.toolbox.items[idx].appPath = appPath
            settings.toolbox.items[idx].enabled = true
        }
        persistSettings()
        refreshIntegrationStatus(forceContainerProbe: false)
        lastStatusMessage = "已关联快捷笔记：\(appPath)"
    }

    func setQuickNoteLinkageEnabled(_ enabled: Bool) {
        if let idx = settings.toolbox.items.firstIndex(where: { $0.kind == .quickNoteEditor }) {
            settings.toolbox.items[idx].enabled = enabled
            persistSettings()
        }
    }

    func sampleMemoryFootprint() {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size) / 4
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
            }
        }
        if kerr == KERN_SUCCESS {
            memoryFootprintMB = Double(info.phys_footprint) / (1024.0 * 1024.0)
        }
        let sampledExt = Self.sampleFinderExtensionFootprint()
        extensionPID = sampledExt.pid
        extensionMemoryFootprintMB = sampledExt.mb
    }

    private static func sampleFinderExtensionFootprint() -> (pid: Int32?, mb: Double?) {
        let expectedPath = Bundle.main.bundleURL
            .appendingPathComponent("Contents/PlugIns/QuickExtensionsFinder.appex/Contents/MacOS/QuickExtensionsFinder")
            .path
        var pids = [pid_t](repeating: 0, count: 4096)
        let rawCount = Darwin.proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        let maxIndex = max(0, min(Int(rawCount), pids.count))
        var fallbackPID: Int32?

        for i in 0..<maxIndex {
            let pid = pids[i]
            guard pid > 0 else { continue }
            var pathBuf = [CChar](repeating: 0, count: 4096)
            let len = Darwin.proc_pidpath(pid, &pathBuf, UInt32(pathBuf.count))
            guard len > 0 else { continue }
            let path = String(cString: pathBuf)
            if path == expectedPath {
                return (pid, readPhysFootprintMB(pid: pid))
            }
            if fallbackPID == nil, path.hasSuffix("/QuickExtensionsFinder.appex/Contents/MacOS/QuickExtensionsFinder") {
                fallbackPID = pid
            }
        }
        if let fallbackPID {
            return (fallbackPID, readPhysFootprintMB(pid: fallbackPID))
        }
        return (nil, nil)
    }

    private static func readPhysFootprintMB(pid: pid_t) -> Double? {
        var rusage = rusage_info_v4()
        let rc = withUnsafeMutableBytes(of: &rusage) { rawPtr -> Int32 in
            guard let base = rawPtr.baseAddress else { return -1 }
            let ptr = base.assumingMemoryBound(to: rusage_info_t?.self)
            return Darwin.proc_pid_rusage(pid, RUSAGE_INFO_V4, ptr)
        }
        guard rc == 0 else { return nil }
        return Double(rusage.ri_phys_footprint) / (1024.0 * 1024.0)
    }

    func setShowInDock(_ enabled: Bool) {
        guard enabled != showInDock || enabled != settings.general.showInDock else {
            return
        }
        showInDock = enabled
        settings.general.showInDock = enabled
        persistSettings()
        applyDockVisibility(enabled, keepWindowFront: true)
    }

    func applyDockVisibility(_ showInDock: Bool, keepWindowFront: Bool = false) {
        guard let app = NSApp else { return }
        let targetPolicy: NSApplication.ActivationPolicy = showInDock ? .regular : .accessory
        guard app.activationPolicy() != targetPolicy else { return }

        let visibleKeyWindows: [NSWindow] = keepWindowFront
            ? app.windows.filter { win in
                win.isVisible && win.canBecomeKey && !win.className.contains("StatusBar")
            }
            : []

        app.setActivationPolicy(targetPolicy)

        if keepWindowFront {
            DispatchQueue.main.async {
                app.activate(ignoringOtherApps: true)
                for win in visibleKeyWindows {
                    win.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    func setShowMenuBarIcon(_ enabled: Bool) {
        guard enabled != showMenuBarIcon || enabled != settings.general.showMenuBarIcon else {
            return
        }
        showMenuBarIcon = enabled
        settings.general.showMenuBarIcon = enabled
        persistSettings()
    }

    func persistSettings(bumpRevision: Bool = true) {
        guard !isPersistingSettings else { return }
        isPersistingSettings = true
        defer { isPersistingSettings = false }

        if bumpRevision {
            settings.revision += 1
        }
        do {
            try store.writeSettingsAtomically(settings)
            MenuIconCacheBaker.bakeAllAsync(for: settings, store: store)
            let resolved = store.resolveContainer()
            if containerResolution != resolved {
                containerResolution = resolved
            }
            DistributedNotificationCenter.default().postNotificationName(
                FrostClickConstants.configUpdatedNotification,
                object: nil,
                userInfo: nil,
                deliverImmediately: true
            )
            if lastErrorMessage != nil {
                lastErrorMessage = nil
            }
            refreshHealthDiagnostics(forceContainerProbe: false)
        } catch {
            lastErrorMessage = "保存配置失败：\(error.localizedDescription)"
        }
    }

    func openExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        settings.general.launchAtLogin = enabled
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            persistSettings()
        } catch {
            // Ad-hoc builds may decline SMAppService; record message without crashing.
            lastStatusMessage = "开机启动设置已保存（注意：未签名本地包可能受系统登录项策略限制）。"
            persistSettings()
        }
    }

    func addCustomScopeFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "添加到自定义范围"
        guard panel.runModal() == .OK else { return }
        let home = SharedContainerStore.realUserHomeURL().path
        for url in panel.urls {
            let abbr = FolderShortcutItem.abbreviateHomePath(url.path, homePath: home)
            if !settings.general.customScopePaths.contains(abbr) {
                settings.general.customScopePaths.append(abbr)
            }
        }
        persistSettings()
    }

    // MARK: - New File Templates

    func importTemplateFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "导入模板文件"
        guard panel.runModal() == .OK, let srcURL = panel.url else { return }

        do {
            let dir = try store.templatesDirectoryURL()
            let id = "tpl.imported.\(UUID().uuidString)"
            let ext = srcURL.pathExtension
            let storedName = ext.isEmpty ? id : "\(id).\(ext)"
            let dst = dir.appendingPathComponent(storedName)
            try Data(contentsOf: srcURL).write(to: dst, options: [.atomic])

            let stem = srcURL.deletingPathExtension().lastPathComponent
            let item = NewFileTemplateItem(
                id: id,
                enabled: true,
                name: stem.isEmpty ? srcURL.lastPathComponent : stem,
                defaultStem: stem.isEmpty ? "未命名" : stem,
                suffix: ext,
                pinToMainMenu: false,
                kind: .importedFile,
                body: "",
                importedRelativePath: storedName
            )
            settings.newFile.templates.append(item)
            persistSettings()
            lastStatusMessage = "已导入模板「\(item.name)」。"
        } catch {
            lastErrorMessage = "导入模板失败：\(error.localizedDescription)"
        }
    }

    func resetNewFileTemplates() {
        settings.newFile = FrostClickSettings.defaultNewFileSettings()
        persistSettings()
        lastStatusMessage = "已重置新建文件预设。"
    }

    func addMissingDeveloperPresets() {
        var added = 0
        for preset in FrostClickSettings.developerPresets {
            if !settings.newFile.templates.contains(where: { $0.id == preset.id }) {
                settings.newFile.templates.append(preset)
                added += 1
            }
        }
        if added > 0 {
            persistSettings()
            MenuIconCacheBaker.bakeAllAsync(for: settings, store: store, force: true)
            lastStatusMessage = "已补充 \(added) 项开发者文件模板（默认关闭，按需勾选启用）。"
        } else {
            lastStatusMessage = "当前已包含全部开发者预设模板。"
        }
    }

    func upsertCustomTextTemplate(_ template: NewFileTemplateItem) {
        if let idx = settings.newFile.templates.firstIndex(where: { $0.id == template.id }) {
            settings.newFile.templates[idx] = template
            lastStatusMessage = "已保存模板「\(template.name)」。"
        } else {
            settings.newFile.templates.append(template)
            lastStatusMessage = "已新建模板「\(template.name)」。"
        }
        persistSettings()
        MenuIconCacheBaker.bakeAllAsync(for: settings, store: store, force: true)
    }

    // MARK: - Send To & Favorites

    func addSendToFolder() {
        guard let picked = pickFolder(prompt: "添加发送目标文件夹") else { return }
        addSendTo(rawPath: picked.path, displayName: picked.displayName)
    }

    func addSendTo(rawPath: String, displayName: String? = nil) {
        let home = SharedContainerStore.realUserHomeURL().path
        let abbr = FolderShortcutItem.abbreviateHomePath(rawPath, homePath: home)
        guard !settings.sendTo.destinations.contains(where: { $0.path == abbr }) else {
            lastStatusMessage = "该目录已在「发送文件到…」列表中。"
            return
        }
        let name = displayName ?? URL(fileURLWithPath: rawPath).lastPathComponent
        settings.sendTo.destinations.append(FolderShortcutItem(path: abbr, displayName: name))
        persistSettings()
        lastStatusMessage = "已添加发送目标「\(name)」。"
    }

    func relocateFolderItem(id: String, inFavorites: Bool) {
        guard let picked = pickFolder(prompt: "重新定位目录") else { return }
        if inFavorites {
            if let idx = settings.favorites.items.firstIndex(where: { $0.id == id }) {
                settings.favorites.items[idx].path = picked.path
                persistSettings()
                lastStatusMessage = "已更新常用目录「\(settings.favorites.items[idx].displayName)」路径。"
            }
        } else {
            if let idx = settings.sendTo.destinations.firstIndex(where: { $0.id == id }) {
                settings.sendTo.destinations[idx].path = picked.path
                persistSettings()
                lastStatusMessage = "已更新发送目标「\(settings.sendTo.destinations[idx].displayName)」路径。"
            }
        }
    }

    func resetSendTo() {
        settings.sendTo = FrostClickSettings.defaultSendToSettings()
        persistSettings()
        lastStatusMessage = "已重置「发送文件到…」列表。"
    }

    func addFavoriteFolder() {
        guard let picked = pickFolder(prompt: "添加到常用目录") else { return }
        addFavorite(rawPath: picked.path, displayName: picked.displayName)
    }

    func addFavorite(rawPath: String, displayName: String? = nil) {
        let home = SharedContainerStore.realUserHomeURL().path
        let abbr = FolderShortcutItem.abbreviateHomePath(rawPath, homePath: home)
        guard !settings.favorites.items.contains(where: { $0.path == abbr }) else {
            lastStatusMessage = "该目录已在常用目录中。"
            return
        }
        let name = displayName ?? URL(fileURLWithPath: rawPath).lastPathComponent
        settings.favorites.items.append(FolderShortcutItem(path: abbr, displayName: name))
        persistSettings()
    }

    func resetFavorites() {
        settings.favorites = FrostClickSettings.defaultFavoritesSettings()
        persistSettings()
        lastStatusMessage = "已重置常用目录列表。"
    }

    func openFavoriteInFinder(_ fav: FolderShortcutItem) {
        let url = fav.resolvedURL(homeDirectory: SharedContainerStore.realUserHomeURL())
        NSWorkspace.shared.open(url)
    }

    // MARK: - Folder Icons

    func importCustomFolderIcon() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.png, .jpeg, .icns, .tiff]
        panel.prompt = "导入自定义图标"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let item = try FolderIconService.importCustomIconImage(from: url, store: store)
            settings.folderIcons.customIcons.append(item)
            persistSettings()
            MenuIconCacheBaker.bakeAllAsync(for: settings, store: store, force: true)
            lastStatusMessage = "已导入自定义图标「\(item.name)」。"
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func applyPresetIconInteractively(_ preset: FolderIconPreset) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "应用图标到选中项目"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let count = FolderIconService.applyPreset(preset, to: panel.urls)
        lastStatusMessage = "已为 \(count) 个项目应用「\(preset.name)」图标。"
    }

    func applyCustomIconInteractively(_ item: CustomFolderIconItem) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "应用自定义图标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let count = FolderIconService.applyCustomIcon(relativePath: item.relativePath, to: panel.urls, store: store)
        lastStatusMessage = "已为 \(count) 个项目应用「\(item.name)」图标。"
    }

    func resetFolderIconInteractively() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "恢复默认图标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let count = FolderIconService.resetIcon(on: panel.urls)
        lastStatusMessage = "已恢复 \(count) 个项目默认图标。"
    }

    // MARK: - Portable Settings Import / Export

    func exportSettingsJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "quick-extensions-settings.json"
        panel.prompt = "导出脱敏配置"
        guard panel.runModal() == .OK, let dest = panel.url else { return }

        do {
            let home = SharedContainerStore.realUserHomeURL().path
            let portable = settings.sanitizedForExport(homePath: home)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(portable)
            try data.write(to: dest, options: [.atomic])
            lastStatusMessage = "已导出脱敏配置文件「\(dest.lastPathComponent)」。"
        } catch {
            lastErrorMessage = "导出配置失败：\(error.localizedDescription)"
        }
    }

    func importSettingsJSON() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        panel.prompt = "导入配置"
        guard panel.runModal() == .OK, let src = panel.url else { return }

        do {
            let data = try Data(contentsOf: src)
            let decoded = try JSONDecoder().decode(FrostClickSettings.self, from: data)
            settings = settings.applyingImportedPortable(decoded)
            showInDock = settings.general.showInDock
            showMenuBarIcon = settings.general.showMenuBarIcon
            persistSettings()
            applyDockVisibility(showInDock, keepWindowFront: true)
            MenuIconCacheBaker.bakeAllAsync(for: settings, store: store, force: true)
            lastStatusMessage = "已导入配置「\(src.lastPathComponent)」，并保留本机私有导入模板与图标。"
        } catch {
            lastErrorMessage = "导入配置失败（JSON 格式无效）：\(error.localizedDescription)"
        }
    }

    // MARK: - Toolbox

    func addOpenAppAction() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "添加应用"
        guard panel.runModal() == .OK, let appURL = panel.url else { return }
        addOpenApp(from: appURL)
    }

    func addOpenApp(from appURL: URL) {
        guard appURL.pathExtension.lowercased() == "app" else {
            lastErrorMessage = "仅支持添加 .app 应用程序。"
            return
        }
        guard !settings.toolbox.items.contains(where: { $0.kind == .openApp && $0.appPath == appURL.path }) else {
            lastStatusMessage = "该应用已在右键动作列表中。"
            return
        }
        let appName = appURL.deletingPathExtension().lastPathComponent
        let item = ToolboxActionItem(
            id: "tool.app.\(UUID().uuidString)",
            kind: .openApp,
            enabled: true,
            displayName: "用 \(appName) 打开",
            appPath: appURL.path
        )
        settings.toolbox.items.insert(item, at: 0)
        persistSettings()
        MenuIconCacheBaker.bakeAllAsync(for: settings, store: store, force: true)
        lastStatusMessage = "已添加「用 \(appName) 打开」。"
    }

    func rebindOpenAppPath(id: String) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "重新定位应用"
        guard panel.runModal() == .OK, let appURL = panel.url,
              let idx = settings.toolbox.items.firstIndex(where: { $0.id == id }) else {
            return
        }
        settings.toolbox.items[idx].appPath = appURL.path
        persistSettings()
        MenuIconCacheBaker.bakeAllAsync(for: settings, store: store, force: true)
        lastStatusMessage = "已更新「\(settings.toolbox.items[idx].displayName)」应用路径。"
    }

    func testOpenApp(_ action: ToolboxActionItem) {
        guard let appPath = action.appPath, FileManager.default.fileExists(atPath: appPath) else {
            lastErrorMessage = "未找到应用：\(action.appPath ?? "")"
            return
        }
        let appURL = URL(fileURLWithPath: appPath)
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, err in
            Task { @MainActor in
                if let err {
                    self?.lastErrorMessage = "测试打开失败：\(err.localizedDescription)"
                } else {
                    self?.lastStatusMessage = "已测试启动「\(appURL.deletingPathExtension().lastPathComponent)」。"
                }
            }
        }
    }

    func resetToolbox() {
        settings.toolbox = FrostClickSettings.defaultToolboxSettings()
        persistSettings()
        lastStatusMessage = "已重置工具箱动作。"
    }

    // MARK: - Handoff & Services

    func handleHandoffURL(_ url: URL) {
        guard url.scheme == FrostClickConstants.urlScheme,
              url.host == FrostClickConstants.handoffHost,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let requestId = components.queryItems?.first(where: { $0.name == "id" })?.value else {
            return
        }
        processRequest(id: requestId)
    }

    func handleSystemServiceURLs(_ urls: [URL]) {
        serviceReceivedURLs = urls
        lastStatusMessage = "已从系统服务接收 \(urls.count) 个目标。"
        onOpenQuickActionWindow?()
    }

    func pickServiceTargets() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "选择目标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        serviceReceivedURLs = panel.urls
        lastStatusMessage = "已选择 \(panel.urls.count) 个目标。"
    }

    func executeQuickAction(_ kind: ExtensionCommandKind, payloadId: String? = nil, extraParam: String? = nil) {
        guard !serviceReceivedURLs.isEmpty else {
            lastErrorMessage = "请先选择一个或多个文件/文件夹。"
            return
        }
        let containerPath: String? = serviceReceivedURLs.first.map { first in
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir), isDir.boolValue {
                return first.path
            }
            return first.deletingLastPathComponent().path
        }
        let cmd = ExtensionHandoffCommand(
            commandKind: kind,
            payloadId: payloadId,
            extraParam: extraParam,
            targetPaths: serviceReceivedURLs.map(\.path),
            containerPath: containerPath
        )
        executor.execute(command: cmd, settings: settings)
    }

    func runManualCommand(_ kind: ExtensionCommandKind, payloadId: String? = nil, extraParam: String? = nil) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "选择目标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }

        let containerPath = panel.urls.first.map { first -> String in
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir), isDir.boolValue {
                return first.path
            }
            return first.deletingLastPathComponent().path
        }

        let cmd = ExtensionHandoffCommand(
            commandKind: kind,
            payloadId: payloadId,
            extraParam: extraParam,
            targetPaths: panel.urls.map(\.path),
            containerPath: containerPath
        )
        executor.execute(command: cmd, settings: settings)
    }

    private func startRequestsDirectoryWatcher() {
        guard let reqDir = try? store.requestsDirectoryURL() else { return }
        requestsWatcher.start(directoryURL: reqDir) { [weak self] in
            Task { @MainActor in
                self?.consumePendingQueue()
            }
        }
    }

    private func consumePendingQueue() {
        for id in queue.pendingRequestIDs() {
            processRequest(id: id, silentIfAlreadyClaimed: true)
        }
    }

    private func processRequest(id: String, silentIfAlreadyClaimed: Bool = true) {
        switch queue.claim(requestId: id) {
        case let .success(envelope):
            if let command = envelope.command {
                executor.execute(command: command, settings: settings)
            }
        case let .failure(err):
            if silentIfAlreadyClaimed && err.code == "STALE_REQUEST" {
                return
            }
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
        }
    }

    private func pickFolder(prompt: String) -> FolderShortcutItem? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = prompt
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        let home = SharedContainerStore.realUserHomeURL().path
        let abbr = FolderShortcutItem.abbreviateHomePath(url.path, homePath: home)
        return FolderShortcutItem(path: abbr, displayName: url.lastPathComponent)
    }
}
