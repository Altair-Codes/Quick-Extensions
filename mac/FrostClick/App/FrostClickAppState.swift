import AppKit
import FinderSync
import Foundation
import Observation
import ServiceManagement

enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case newFile
    case sendTo
    case favorites
    case folderIcons
    case toolbox
    case updates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "通用设置"
        case .newFile: return "新建文件"
        case .sendTo: return "发送文件到…"
        case .favorites: return "常用目录"
        case .folderIcons: return "文件（夹）图标"
        case .toolbox: return "工具箱"
        case .updates: return "应用内更新"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape.fill"
        case .newFile: return "doc.badge.plus"
        case .sendTo: return "arrow.right.doc.on.clipboard"
        case .favorites: return "heart.fill"
        case .folderIcons: return "folder.fill"
        case .toolbox: return "square.grid.2x2.fill"
        case .updates: return "arrow.down.circle.fill"
        }
    }

    var badgeColor: NSColor {
        switch self {
        case .general: return .systemBlue
        case .newFile: return .systemCyan
        case .sendTo: return .systemGreen
        case .favorites: return .systemPink
        case .folderIcons: return .systemOrange
        case .toolbox: return .systemPurple
        case .updates: return .systemTeal
        }
    }
}

@MainActor
@Observable
final class FrostClickAppState {
    var selectedSection: SettingsSection = .general
    var showMenuBarIcon: Bool
    var settings: FrostClickSettings
    var extensionEnabled: Bool?
    var containerResolution: SharedContainerResolution = .unavailable(reason: "未检测")
    var rustVersionText: String = "读取中…"
    var lastStatusMessage: String = "已就绪"
    var lastErrorMessage: String?
    var fileInfoItems: [FileInfoItemDetails] = []
    var serviceReceivedURLs: [URL] = []

    @ObservationIgnored
    let store: SharedContainerStore
    @ObservationIgnored
    private let queue: RequestHandoffQueue
    @ObservationIgnored
    private let executor: ActionExecutionEngine
    @ObservationIgnored
    private var notificationObserver: NSObjectProtocol?
    @ObservationIgnored
    var onOpenFileInfoWindow: (() -> Void)?
    @ObservationIgnored
    var onOpenSettingsWindow: (() -> Void)?
    @ObservationIgnored
    private var isPersistingSettings = false

    init() {
        let store = SharedContainerStore()
        let loadedSettings = store.readSettings() ?? .defaultSettings()
        self.store = store
        self.queue = RequestHandoffQueue(store: store)
        self.executor = ActionExecutionEngine(store: store)
        self.settings = loadedSettings
        self.showMenuBarIcon = loadedSettings.general.showMenuBarIcon

        loadRustVersion()
        refreshIntegrationStatus()
        persistSettings(bumpRevision: false)
        _ = queue.sweepExpiredRequests()
        consumePendingQueue()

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

    func refreshIntegrationStatus() {
        extensionEnabled = FIFinderSyncController.isExtensionEnabled
        containerResolution = store.resolveContainer()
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

    // MARK: - Send To & Favorites

    func addSendToFolder() {
        guard let picked = pickFolder(prompt: "添加发送目标文件夹") else { return }
        settings.sendTo.destinations.append(picked)
        persistSettings()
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
        NSWorkspace.shared.activateFileViewerSelecting([url])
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
            lastStatusMessage = "已导入自定义图标「\(item.name)」。"
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func applyPresetIconInteractively(_ preset: FolderIconPreset) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "应用图标到选中文件夹"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let count = FolderIconService.applyPreset(preset, to: panel.urls)
        lastStatusMessage = "已为 \(count) 个文件夹应用「\(preset.name)」图标。"
    }

    func applyCustomIconInteractively(_ item: CustomFolderIconItem) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "应用自定义图标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let count = FolderIconService.applyCustomIcon(relativePath: item.relativePath, to: panel.urls, store: store)
        lastStatusMessage = "已为 \(count) 个文件夹应用「\(item.name)」图标。"
    }

    func resetFolderIconInteractively() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "恢复默认图标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        let count = FolderIconService.resetIcon(on: panel.urls)
        lastStatusMessage = "已恢复 \(count) 个文件夹默认图标。"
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
        lastStatusMessage = "已添加「用 \(appName) 打开」。"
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
        onOpenSettingsWindow?()
    }

    func runManualCommand(_ kind: ExtensionCommandKind, payloadId: String? = nil, extraParam: String? = nil) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "选择目标"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }

        let cmd = ExtensionHandoffCommand(
            commandKind: kind,
            payloadId: payloadId,
            extraParam: extraParam,
            targetPaths: panel.urls.map(\.path),
            containerPath: panel.urls.first?.deletingLastPathComponent().path
        )
        executor.execute(command: cmd, settings: settings)
    }

    private func consumePendingQueue() {
        for id in queue.pendingRequestIDs() {
            processRequest(id: id)
        }
    }

    private func processRequest(id: String) {
        switch queue.claim(requestId: id) {
        case let .success(envelope):
            if let command = envelope.command {
                executor.execute(command: command, settings: settings)
            }
        case let .failure(err):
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
