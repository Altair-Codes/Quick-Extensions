import AppKit
import FinderSync
import Foundation

public enum HealthCheckKind: String, CaseIterable, Identifiable, Sendable {
    case finderExtension
    case sharedContainerAndCache
    case bookmarksAndFolders
    case companionLinkage

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .finderExtension: return "Finder 右键扩展"
        case .sharedContainerAndCache: return "共享容器与图标缓存"
        case .bookmarksAndFolders: return "安全书签与目录有效性"
        case .companionLinkage: return "伴生应用联动一致性"
        }
    }
}

public enum HealthCheckSeverity: Equatable, Sendable {
    case healthy
    case warning
    case critical

    public var isIssue: Bool {
        self != .healthy
    }
}

public enum HealthRepairActionKind: String, Equatable, Hashable, Sendable {
    case openExtensionSettings
    case recheckExtension
    case rebuildContainerAndCache
    case repairBookmarksAndFolders
    case reauthorizeFolder
    case locateQuickNote
    case disableQuickNoteLinkage
    case downloadQuickNote
    case locateQuickZip
    case disableQuickZipLinkage
    case downloadQuickZip
}

public struct HealthRepairAction: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let kind: HealthRepairActionKind
    public let isPrimary: Bool

    public init(
        id: String? = nil,
        title: String,
        kind: HealthRepairActionKind,
        isPrimary: Bool = false
    ) {
        self.id = id ?? kind.rawValue
        self.title = title
        self.kind = kind
        self.isPrimary = isPrimary
    }
}

public struct HealthCheckItem: Identifiable, Equatable, Sendable {
    public let kind: HealthCheckKind
    public let severity: HealthCheckSeverity
    public let summary: String
    public let detail: String
    public let affectedPaths: [String]
    public let actions: [HealthRepairAction]
    public var lastFeedback: String?

    public var id: HealthCheckKind { kind }

    public init(
        kind: HealthCheckKind,
        severity: HealthCheckSeverity,
        summary: String,
        detail: String,
        affectedPaths: [String] = [],
        actions: [HealthRepairAction] = [],
        lastFeedback: String? = nil
    ) {
        self.kind = kind
        self.severity = severity
        self.summary = summary
        self.detail = detail
        self.affectedPaths = affectedPaths
        self.actions = actions
        self.lastFeedback = lastFeedback
    }
}

public struct HealthDiagnosticsReport: Equatable, Sendable {
    public let items: [HealthCheckItem]
    public let checkedAt: Date

    public init(items: [HealthCheckItem], checkedAt: Date = Date()) {
        self.items = items
        self.checkedAt = checkedAt
    }

    public var issueItems: [HealthCheckItem] {
        items.filter { $0.severity.isIssue }
    }

    public var issueCount: Int {
        issueItems.count
    }

    public var healthyCount: Int {
        items.count - issueCount
    }

    public var isAllHealthy: Bool {
        issueCount == 0
    }

    public var highestSeverity: HealthCheckSeverity {
        if items.contains(where: { $0.severity == .critical }) {
            return .critical
        }
        if items.contains(where: { $0.severity == .warning }) {
            return .warning
        }
        return .healthy
    }

    public var summaryHeadline: String {
        if isAllHealthy {
            return "系统健康 · \(items.count) 项检查正常"
        }
        if issueCount == 1, let only = issueItems.first {
            return only.summary
        }
        return "发现 \(issueCount) 项异常，建议按项或一键修复"
    }

    public var summaryDetail: String {
        if isAllHealthy {
            return "Finder 扩展、共享容器、书签目录与伴生联动均就绪。"
        }
        if issueCount == 1, let only = issueItems.first {
            return only.detail
        }
        return issueItems.map { "\($0.kind.title)：\($0.summary)" }.joined(separator: " · ")
    }

    public func item(for kind: HealthCheckKind) -> HealthCheckItem? {
        items.first { $0.kind == kind }
    }
}

public struct HealthRepairOutcome: Equatable, Sendable {
    public let repairedCount: Int
    public let messages: [String]
    public let feedbackByKind: [HealthCheckKind: String]
    public let openedExternalSettings: Bool

    public init(
        repairedCount: Int,
        messages: [String],
        feedbackByKind: [HealthCheckKind: String] = [:],
        openedExternalSettings: Bool = false
    ) {
        self.repairedCount = repairedCount
        self.messages = messages
        self.feedbackByKind = feedbackByKind
        self.openedExternalSettings = openedExternalSettings
    }
}

/// Optional simulation mode strictly activated via explicit `QUICKEXTENSIONS_SIMULATE_HEALTH_ISSUE`
/// environment variable (or unit-test injection). Completely inactive during normal user runs.
public enum HealthSimulationScenario: String, Equatable, Sendable {
    case extensionDisabled
    case containerUnavailable
    case brokenFolders
    case companionMissing

    public static func fromEnvironment(_ env: [String: String] = ProcessInfo.processInfo.environment) -> HealthSimulationScenario? {
        guard let raw = env["QUICKEXTENSIONS_SIMULATE_HEALTH_ISSUE"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        return HealthSimulationScenario(rawValue: raw)
    }
}

/// Host-only self-check and one-click repair engine for QuickExtensions.
/// Strictly never compiled into `FrostClickFinder.appex`.
final class HealthDiagnosticsEngine {
    typealias ExtensionEnabledProvider = () -> Bool
    typealias CompanionLocator = (_ customPath: String?) -> URL?

    private let store: SharedContainerStore
    private let bookmarkManager: ScopeBookmarkManager
    private let homeDirectoryProvider: () -> URL
    private let extensionEnabledProvider: ExtensionEnabledProvider
    private let quickNoteLocator: CompanionLocator
    private let quickZipLocator: CompanionLocator
    private let fileManager: FileManager
    private(set) var activeSimulation: HealthSimulationScenario?

    init(
        store: SharedContainerStore,
        bookmarkManager: ScopeBookmarkManager,
        homeDirectoryProvider: @escaping () -> URL = { SharedContainerStore.realUserHomeURL() },
        extensionEnabledProvider: @escaping ExtensionEnabledProvider = { FIFinderSyncController.isExtensionEnabled },
        quickNoteLocator: @escaping CompanionLocator = { QuickNoteLinkageHelper.locateQuickNoteAppURL(customPath: $0) },
        quickZipLocator: @escaping CompanionLocator = { QuickZipLinkageHelper.locateQuickZipAppURL(customPath: $0) },
        fileManager: FileManager = .default,
        simulation: HealthSimulationScenario? = HealthSimulationScenario.fromEnvironment()
    ) {
        self.store = store
        self.bookmarkManager = bookmarkManager
        self.homeDirectoryProvider = homeDirectoryProvider
        self.extensionEnabledProvider = extensionEnabledProvider
        self.quickNoteLocator = quickNoteLocator
        self.quickZipLocator = quickZipLocator
        self.fileManager = fileManager
        self.activeSimulation = simulation
    }

    /// Resolves an active simulation scenario after a repair action succeeds so UI transitions cleanly to green.
    func clearSimulationIfMatching(_ scenario: HealthSimulationScenario) {
        if activeSimulation == scenario {
            activeSimulation = nil
        }
    }

    func evaluate(
        settings: FrostClickSettings,
        extensionMemoryMB: Double? = nil,
        forceContainerProbe: Bool = false,
        previousFeedback: [HealthCheckKind: String] = [:]
    ) -> HealthDiagnosticsReport {
        let items: [HealthCheckItem] = [
            checkFinderExtension(extensionMemoryMB: extensionMemoryMB, feedback: previousFeedback[.finderExtension]),
            checkContainerAndIconCache(
                settings: settings,
                forceContainerProbe: forceContainerProbe,
                feedback: previousFeedback[.sharedContainerAndCache]
            ),
            checkBookmarksAndFolders(settings: settings, feedback: previousFeedback[.bookmarksAndFolders]),
            checkCompanionLinkage(settings: settings, feedback: previousFeedback[.companionLinkage]),
        ]
        return HealthDiagnosticsReport(items: items, checkedAt: Date())
    }

    // MARK: - Dimension 1: Finder Extension

    private func checkFinderExtension(extensionMemoryMB: Double?, feedback: String?) -> HealthCheckItem {
        let simulatedDisabled = (activeSimulation == .extensionDisabled)
        let enabled = simulatedDisabled ? false : extensionEnabledProvider()

        if !enabled {
            return HealthCheckItem(
                kind: .finderExtension,
                severity: .critical,
                summary: "Finder 右键扩展尚未启用",
                detail: "需在「系统设置 → 扩展 → 访达扩展」勾选「快捷扩展」，Finder 右键菜单才会生效。",
                actions: [
                    HealthRepairAction(title: "开启扩展", kind: .openExtensionSettings, isPrimary: true),
                    HealthRepairAction(title: "复检", kind: .recheckExtension, isPrimary: false),
                ],
                lastFeedback: feedback
            )
        }

        if let mem = extensionMemoryMB, mem >= 20.0 {
            return HealthCheckItem(
                kind: .finderExtension,
                severity: .warning,
                summary: String(format: "扩展内存占用偏高（%.1f MB）", mem),
                detail: "当前 Finder 扩展超出 20 MB 轻量警戒线，建议重建图标缓存并在复检后观察。",
                actions: [
                    HealthRepairAction(title: "重建图标缓存", kind: .rebuildContainerAndCache, isPrimary: true),
                    HealthRepairAction(title: "复检", kind: .recheckExtension, isPrimary: false),
                ],
                lastFeedback: feedback
            )
        }

        let detailText: String = {
            if let mem = extensionMemoryMB {
                return String(format: "访达扩展已启用并处于事件驱动低占用模式（扩展 %.1f MB）。", mem)
            }
            return "访达扩展已启用，待 Finder 右键触发时按需响应。"
        }()

        return HealthCheckItem(
            kind: .finderExtension,
            severity: .healthy,
            summary: "已启用并运行正常",
            detail: detailText,
            lastFeedback: feedback
        )
    }

    // MARK: - Dimension 2: Shared Container & Menu Icon Cache

    private func checkContainerAndIconCache(
        settings: FrostClickSettings,
        forceContainerProbe: Bool,
        feedback: String?
    ) -> HealthCheckItem {
        if activeSimulation == .containerUnavailable {
            return HealthCheckItem(
                kind: .sharedContainerAndCache,
                severity: .critical,
                summary: "共享配置目录或图标缓存异常",
                detail: "检测到共享目录写入受阻或预烘焙图标缓存缺失，右键菜单可能无法同步最新设置。",
                actions: [
                    HealthRepairAction(title: "重建共享目录与缓存", kind: .rebuildContainerAndCache, isPrimary: true),
                ],
                lastFeedback: feedback
            )
        }

        let resolution = store.resolveContainer(forceRefresh: forceContainerProbe)
        guard resolution.isAvailable, let rootDir = try? store.containerDirectory() else {
            let reason: String = {
                if case let .unavailable(r) = resolution { return r }
                return "无法访问共享配置目录"
            }()
            return HealthCheckItem(
                kind: .sharedContainerAndCache,
                severity: .critical,
                summary: "共享存储不可写",
                detail: "存储诊断：\(reason)。可点击一键重建配置目录与预烘焙缓存。",
                actions: [
                    HealthRepairAction(title: "重建共享目录与缓存", kind: .rebuildContainerAndCache, isPrimary: true),
                ],
                lastFeedback: feedback
            )
        }

        let settingsURL = rootDir.appendingPathComponent("settings.json", isDirectory: false)
        let settingsExists = fileManager.fileExists(atPath: settingsURL.path)
        let isWritable = probeWritable(directory: rootDir)

        if !isWritable || !settingsExists {
            let issueSummary = !isWritable ? "共享配置目录不可写" : "共享配置文件缺失"
            let issueDetail = !isWritable
                ? "目录 \(rootDir.path) 写入探针失败，扩展将无法读取最新配置。"
                : "未找到 \(settingsURL.lastPathComponent)，重建后会立即回写当前配置与图标缓存。"
            return HealthCheckItem(
                kind: .sharedContainerAndCache,
                severity: .critical,
                summary: issueSummary,
                detail: issueDetail,
                affectedPaths: [rootDir.path],
                actions: [
                    HealthRepairAction(title: "重建共享目录与缓存", kind: .rebuildContainerAndCache, isPrimary: true),
                ],
                lastFeedback: feedback
            )
        }

        let iconStats = inspectMenuIconCache(rootDir: rootDir, settings: settings)
        if !iconStats.isComplete {
            return HealthCheckItem(
                kind: .sharedContainerAndCache,
                severity: .warning,
                summary: "图标缓存不完整（缺少 \(iconStats.missingCount) 项）",
                detail: "宿主预烘焙 32×32 PNG 菜单图标缺失（现有 \(iconStats.existingPNGCount) 项），重建后可确保右键菜单图标完整且扩展零驻留泄露。",
                affectedPaths: [iconStats.menuIconsDir.path],
                actions: [
                    HealthRepairAction(title: "重建共享目录与缓存", kind: .rebuildContainerAndCache, isPrimary: true),
                ],
                lastFeedback: feedback
            )
        }

        let modeLabel = resolution.isAppGroupAvailable ? "App Group 共享容器" : "Application Support 共享目录"
        return HealthCheckItem(
            kind: .sharedContainerAndCache,
            severity: .healthy,
            summary: "存储可写 · 图标缓存完整（\(iconStats.existingPNGCount) 项）",
            detail: "\(modeLabel)读写正常，settings.json 与 menu-icons 预烘焙缓存一致。",
            lastFeedback: feedback
        )
    }

    // MARK: - Dimension 3: Bookmarks & Favorite / SendTo Folders

    private func checkBookmarksAndFolders(settings: FrostClickSettings, feedback: String?) -> HealthCheckItem {
        if activeSimulation == .brokenFolders {
            return HealthCheckItem(
                kind: .bookmarksAndFolders,
                severity: .warning,
                summary: "检测到 1 个失效目录引用",
                detail: "路径 ~/Desktop/MissingDemoFolder 已不存在或不可访问，右键直达将无法打开。",
                affectedPaths: ["~/Desktop/MissingDemoFolder"],
                actions: [
                    HealthRepairAction(title: "修复失效项", kind: .repairBookmarksAndFolders, isPrimary: true),
                    HealthRepairAction(title: "重新授权目录…", kind: .reauthorizeFolder, isPrimary: false),
                ],
                lastFeedback: feedback
            )
        }

        let home = homeDirectoryProvider()
        let bookmarkAudit = bookmarkManager.auditBookmarks(fileManager: fileManager)

        var missingPaths: [String] = []
        var missingFavoriteCount = 0
        var missingSendToCount = 0
        var missingCustomScopeCount = 0

        if settings.favorites.enabled {
            for item in settings.favorites.items {
                let resolved = item.resolvedURL(homeDirectory: home)
                if !isReadableDirectory(at: resolved.path) {
                    missingFavoriteCount += 1
                    missingPaths.append(item.path)
                }
            }
        }

        if settings.sendTo.enableMoveTo || settings.sendTo.enableCopyTo {
            for dest in settings.sendTo.destinations {
                let resolved = dest.resolvedURL(homeDirectory: home)
                if !isReadableDirectory(at: resolved.path) {
                    missingSendToCount += 1
                    if !missingPaths.contains(dest.path) {
                        missingPaths.append(dest.path)
                    }
                }
            }
        }

        if settings.general.scopeMode == .customOnly {
            for raw in settings.general.customScopePaths {
                let resolved = FolderShortcutItem(path: raw, displayName: "").resolvedURL(homeDirectory: home)
                if !isReadableDirectory(at: resolved.path) {
                    missingCustomScopeCount += 1
                    if !missingPaths.contains(raw) {
                        missingPaths.append(raw)
                    }
                }
            }
        }

        let bookmarkIssueCount = bookmarkAudit.staleScopeIDs.count
            + bookmarkAudit.brokenScopePaths.count
            + bookmarkAudit.brokenAppPaths.count
        for path in bookmarkAudit.brokenScopePaths + bookmarkAudit.brokenAppPaths where !missingPaths.contains(path) {
            missingPaths.append(path)
        }

        let totalIssues = bookmarkIssueCount + missingFavoriteCount + missingSendToCount + missingCustomScopeCount
        if totalIssues > 0 {
            var parts: [String] = []
            if bookmarkIssueCount > 0 { parts.append("书签异常 \(bookmarkIssueCount) 项") }
            if missingFavoriteCount > 0 { parts.append("常用目录失效 \(missingFavoriteCount) 个") }
            if missingSendToCount > 0 { parts.append("发送目标失效 \(missingSendToCount) 个") }
            if missingCustomScopeCount > 0 { parts.append("自定义范围失效 \(missingCustomScopeCount) 个") }

            let preview = missingPaths.prefix(3).joined(separator: "、")
            let suffix = missingPaths.count > 3 ? " 等 \(missingPaths.count) 处" : ""
            let detail = preview.isEmpty
                ? "部分安全书签已过期，一键修复将刷新有效书签并清理无法恢复的失效条目。"
                : "受影响路径：\(preview)\(suffix)。点击「修复失效项」可刷新有效书签并清理失效路径。"

            return HealthCheckItem(
                kind: .bookmarksAndFolders,
                severity: .warning,
                summary: parts.joined(separator: " · "),
                detail: detail,
                affectedPaths: missingPaths,
                actions: [
                    HealthRepairAction(title: "修复失效项", kind: .repairBookmarksAndFolders, isPrimary: true),
                    HealthRepairAction(title: "重新授权目录…", kind: .reauthorizeFolder, isPrimary: false),
                ],
                lastFeedback: feedback
            )
        }

        let favCount = settings.favorites.items.count
        let sendCount = settings.sendTo.destinations.count
        let bookmarkCount = bookmarkManager.scopes.count + bookmarkManager.apps.count
        let bookmarkNote = bookmarkCount > 0 ? " · 已授权书签 \(bookmarkCount) 项" : ""
        return HealthCheckItem(
            kind: .bookmarksAndFolders,
            severity: .healthy,
            summary: "全部目录与书签均有效",
            detail: "常用目录 \(favCount) 个、发送目标 \(sendCount) 个均可正常访问\(bookmarkNote)。",
            lastFeedback: feedback
        )
    }

    // MARK: - Dimension 4: Companion App Linkage (QuickNote & QuickZip)

    private func checkCompanionLinkage(settings: FrostClickSettings, feedback: String?) -> HealthCheckItem {
        let qnItem = settings.toolbox.items.first { $0.kind == .quickNoteEditor }
        let qzItem = settings.toolbox.items.first { $0.kind == .quickZipArchive }

        let qnEnabled = qnItem?.enabled ?? false
        let qzEnabled = qzItem?.enabled ?? false

        let qnURL = (activeSimulation == .companionMissing) ? nil : quickNoteLocator(qnItem?.appPath)
        let qzURL = (activeSimulation == .companionMissing) ? nil : quickZipLocator(qzItem?.appPath)

        let qnMissingWhenEnabled = qnEnabled && qnURL == nil
        let qzMissingWhenEnabled = qzEnabled && qzURL == nil

        if qnMissingWhenEnabled || qzMissingWhenEnabled {
            var missingNames: [String] = []
            var actions: [HealthRepairAction] = []

            if qnMissingWhenEnabled {
                missingNames.append("QuickNote")
                actions.append(HealthRepairAction(title: "定位 QuickNote…", kind: .locateQuickNote, isPrimary: true))
                actions.append(HealthRepairAction(title: "关闭 QuickNote 联动", kind: .disableQuickNoteLinkage, isPrimary: false))
                actions.append(HealthRepairAction(title: "下载 QuickNote", kind: .downloadQuickNote, isPrimary: false))
            }
            if qzMissingWhenEnabled {
                missingNames.append("QuickZip")
                actions.append(HealthRepairAction(title: "定位 QuickZip…", kind: .locateQuickZip, isPrimary: !qnMissingWhenEnabled))
                actions.append(HealthRepairAction(title: "关闭 QuickZip 联动", kind: .disableQuickZipLinkage, isPrimary: false))
                actions.append(HealthRepairAction(title: "下载 QuickZip", kind: .downloadQuickZip, isPrimary: false))
            }

            return HealthCheckItem(
                kind: .companionLinkage,
                severity: .warning,
                summary: "已启用联动但未找到 \(missingNames.joined(separator: " / "))",
                detail: "对应伴生应用未安装或路径已变动；可重新定位 .app、前往下载或关闭该联动项以保持右键菜单整洁。",
                actions: actions,
                lastFeedback: feedback
            )
        }

        // Healthy or intentionally disabled (no false positive errors when disabled & uninstalled).
        var statusFragments: [String] = []
        if qnEnabled, qnURL != nil {
            statusFragments.append("QuickNote 已联动")
        } else if !qnEnabled {
            statusFragments.append(qnURL != nil ? "QuickNote 已停用联动" : "QuickNote 未启用（跳过）")
        }
        if qzEnabled, qzURL != nil {
            statusFragments.append("QuickZip 已联动")
        } else if !qzEnabled {
            statusFragments.append(qzURL != nil ? "QuickZip 已停用联动" : "QuickZip 未启用（跳过）")
        }

        return HealthCheckItem(
            kind: .companionLinkage,
            severity: .healthy,
            summary: (qnEnabled || qzEnabled) ? "伴生应用联动一致" : "伴生应用联动均未启用",
            detail: statusFragments.joined(separator: " · "),
            lastFeedback: feedback
        )
    }

    // MARK: - Repair Operations

    /// Rebuilds the shared directory, rewrites settings.json atomically, sweeps temp files,
    /// and synchronously re-bakes the 32x32 menu icon cache.
    func repairSharedContainerAndCache(settings: FrostClickSettings) -> Result<String, Error> {
        clearSimulationIfMatching(.containerUnavailable)
        store.invalidateResolutionCache()
        let resolution = store.resolveContainer(forceRefresh: true)
        guard resolution.isAvailable else {
            return .failure(FrostClickErrorDTO.local(
                "PERMISSION_DENIED",
                zh: "共享存储目录仍不可写，请检查 ~/Library/Application Support 权限。",
                recoveryZh: "在系统设置检查磁盘与目录权限后重试。",
                en: "Shared container directory is still not writable.",
                recoveryEn: "Verify folder permissions and retry."
            ))
        }

        do {
            _ = try store.containerDirectory()
            _ = try store.menuIconsDirectoryURL()
            _ = store.sweepStaleTempFiles()
            try store.writeSettingsAtomically(settings)
            MenuIconCacheBaker.bakeAllSync(for: settings, store: store, force: true)
            let dir = try store.menuIconsDirectoryURL()
            let pngCount = ((try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "png" }
                .count
            return .success("已重建共享配置并重新烘焙 \(pngCount) 项菜单图标缓存。")
        } catch {
            return .failure(error)
        }
    }

    /// Refreshes stale bookmarks, removes unrecoverable bookmarks, and prunes dead folder entries
    /// from favorites, sendTo destinations, and custom scope paths.
    func repairBookmarksAndFolders(settings: inout FrostClickSettings) -> String {
        clearSimulationIfMatching(.brokenFolders)
        let bookmarkResult = bookmarkManager.repairBookmarks(fileManager: fileManager)
        let home = homeDirectoryProvider()

        var removedFavs = 0
        if settings.favorites.enabled {
            let before = settings.favorites.items.count
            settings.favorites.items.removeAll { item in
                !isReadableDirectory(at: item.resolvedURL(homeDirectory: home).path)
            }
            removedFavs = before - settings.favorites.items.count
        }

        var removedSendTo = 0
        if settings.sendTo.enableMoveTo || settings.sendTo.enableCopyTo {
            let before = settings.sendTo.destinations.count
            settings.sendTo.destinations.removeAll { dest in
                !isReadableDirectory(at: dest.resolvedURL(homeDirectory: home).path)
            }
            removedSendTo = before - settings.sendTo.destinations.count
        }

        var removedCustomScopes = 0
        if settings.general.scopeMode == .customOnly {
            let before = settings.general.customScopePaths.count
            settings.general.customScopePaths.removeAll { raw in
                let resolved = FolderShortcutItem(path: raw, displayName: "").resolvedURL(homeDirectory: home)
                return !isReadableDirectory(at: resolved.path)
            }
            removedCustomScopes = before - settings.general.customScopePaths.count
        }

        var notes: [String] = []
        if bookmarkResult.refreshedCount > 0 { notes.append("刷新书签 \(bookmarkResult.refreshedCount) 项") }
        if bookmarkResult.removedCount > 0 { notes.append("清理失效书签 \(bookmarkResult.removedCount) 项") }
        if removedFavs > 0 { notes.append("清理失效常用目录 \(removedFavs) 个") }
        if removedSendTo > 0 { notes.append("清理失效发送目标 \(removedSendTo) 个") }
        if removedCustomScopes > 0 { notes.append("清理失效自定义范围 \(removedCustomScopes) 个") }

        if notes.isEmpty {
            return "目录与书签状态正常，无需清理。"
        }
        return "已完成修复：\(notes.joined(separator: "、"))。"
    }

    /// Disables companion linkage items whose apps are currently missing so health returns to clean state.
    func repairMissingCompanionLinkages(settings: inout FrostClickSettings) -> String {
        clearSimulationIfMatching(.companionMissing)
        var disabledNames: [String] = []

        if let idx = settings.toolbox.items.firstIndex(where: { $0.kind == .quickNoteEditor && $0.enabled }),
           quickNoteLocator(settings.toolbox.items[idx].appPath) == nil {
            settings.toolbox.items[idx].enabled = false
            disabledNames.append("QuickNote")
        }
        if let idx = settings.toolbox.items.firstIndex(where: { $0.kind == .quickZipArchive && $0.enabled }),
           quickZipLocator(settings.toolbox.items[idx].appPath) == nil {
            settings.toolbox.items[idx].enabled = false
            disabledNames.append("QuickZip")
        }

        if disabledNames.isEmpty {
            return "伴生应用联动状态已一致。"
        }
        return "已暂时关闭未安装的联动项（\(disabledNames.joined(separator: "、"))），安装后可随时在「右键动作」重新开启。"
    }

    /// Runs automated repairs across all currently failing dimensions.
    /// Extension enablement is delegated via `openExtensionSettings` (or resolves simulation in demo mode).
    func repairAll(
        settings: inout FrostClickSettings,
        report: HealthDiagnosticsReport,
        openExtensionSettings: () -> Void
    ) -> HealthRepairOutcome {
        var repairedCount = 0
        var messages: [String] = []
        var feedbackByKind: [HealthCheckKind: String] = [:]
        var openedExternalSettings = false

        for item in report.issueItems {
            switch item.kind {
            case .finderExtension:
                if activeSimulation == .extensionDisabled {
                    clearSimulationIfMatching(.extensionDisabled)
                    let msg = "已修复扩展启用状态并完成复检。"
                    feedbackByKind[.finderExtension] = msg
                    messages.append(msg)
                    repairedCount += 1
                } else if item.actions.contains(where: { $0.kind == .rebuildContainerAndCache }) {
                    switch repairSharedContainerAndCache(settings: settings) {
                    case let .success(msg):
                        feedbackByKind[.finderExtension] = msg
                        messages.append(msg)
                        repairedCount += 1
                    case let .failure(err):
                        let msg = "重建缓存失败：\(err.localizedDescription)"
                        feedbackByKind[.finderExtension] = msg
                        messages.append(msg)
                    }
                } else {
                    openExtensionSettings()
                    openedExternalSettings = true
                    let msg = "已打开系统扩展设置，请在「访达扩展」勾选「快捷扩展」后点击复检。"
                    feedbackByKind[.finderExtension] = msg
                    messages.append(msg)
                }

            case .sharedContainerAndCache:
                switch repairSharedContainerAndCache(settings: settings) {
                case let .success(msg):
                    feedbackByKind[.sharedContainerAndCache] = msg
                    messages.append(msg)
                    repairedCount += 1
                case let .failure(err):
                    let msg = "重建共享目录失败：\(err.localizedDescription)"
                    feedbackByKind[.sharedContainerAndCache] = msg
                    messages.append(msg)
                }

            case .bookmarksAndFolders:
                let msg = repairBookmarksAndFolders(settings: &settings)
                feedbackByKind[.bookmarksAndFolders] = msg
                messages.append(msg)
                repairedCount += 1

            case .companionLinkage:
                let msg = repairMissingCompanionLinkages(settings: &settings)
                feedbackByKind[.companionLinkage] = msg
                messages.append(msg)
                repairedCount += 1
            }
        }

        return HealthRepairOutcome(
            repairedCount: repairedCount,
            messages: messages,
            feedbackByKind: feedbackByKind,
            openedExternalSettings: openedExternalSettings
        )
    }

    // MARK: - Private Helpers

    private func probeWritable(directory: URL) -> Bool {
        let probeURL = directory.appendingPathComponent(".health-probe-\(UUID().uuidString)")
        do {
            try Data("ok".utf8).write(to: probeURL, options: [.atomic])
            try? fileManager.removeItem(at: probeURL)
            return true
        } catch {
            return false
        }
    }

    private func isReadableDirectory(at path: String) -> Bool {
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        return fileManager.isReadableFile(atPath: path)
    }

    private func inspectMenuIconCache(
        rootDir: URL,
        settings: FrostClickSettings
    ) -> (isComplete: Bool, missingCount: Int, existingPNGCount: Int, menuIconsDir: URL) {
        let menuIconsDir = rootDir.appendingPathComponent("menu-icons", isDirectory: true)
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: menuIconsDir.path, isDirectory: &isDir), isDir.boolValue else {
            return (false, 1, 0, menuIconsDir)
        }

        let files = (try? fileManager.contentsOfDirectory(at: menuIconsDir, includingPropertiesForKeys: nil)) ?? []
        let pngNames = Set(files.filter { $0.pathExtension == "png" }.map(\.lastPathComponent))

        var expectedKeys: Set<String> = [
            MenuIconCacheKey.brandKey,
            MenuIconCacheKey.defaultFolderKey,
        ]
        for spec in MenuSymbolSpec.allStandardSymbols {
            expectedKeys.insert(spec == .brand ? MenuIconCacheKey.brandKey : spec.cacheFilename)
        }
        for preset in FolderIconPreset.builtInPresets {
            expectedKeys.insert(MenuIconCacheKey.presetKey(forId: preset.id))
        }
        for tpl in settings.newFile.templates where tpl.enabled && tpl.kind != .customPrompt {
            expectedKeys.insert(MenuIconCacheKey.templateKey(for: tpl))
        }

        let missing = expectedKeys.subtracting(pngNames)
        return (missing.isEmpty, missing.count, pngNames.count, menuIconsDir)
    }
}
