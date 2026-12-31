import Darwin
import Foundation

public enum SharedContainerResolution: Equatable, Sendable {
    case appGroup(URL)
    case applicationSupport(URL)
    case unavailable(reason: String)

    public var url: URL? {
        switch self {
        case let .appGroup(url), let .applicationSupport(url):
            return url
        case .unavailable:
            return nil
        }
    }

    public var isAppGroupAvailable: Bool {
        if case .appGroup = self { return true }
        return false
    }

    public var isAvailable: Bool {
        url != nil
    }
}

/// Sanitized probe event (never records full private filesystem paths).
public struct ProbeTelemetryEvent: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let timestampEpochMs: UInt64
    public let source: String
    public let menuKind: String
    public let targetKind: String
    public let selectionCount: Int
    public let targetEmpty: Bool
    public let actionId: String?
    public let outcome: String
    public let detail: String?

    public init(
        id: String = UUID().uuidString,
        timestampEpochMs: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000),
        source: String,
        menuKind: String,
        targetKind: String,
        selectionCount: Int,
        targetEmpty: Bool,
        actionId: String? = nil,
        outcome: String,
        detail: String? = nil
    ) {
        self.id = id
        self.timestampEpochMs = timestampEpochMs
        self.source = source
        self.menuKind = menuKind
        self.targetKind = targetKind
        self.selectionCount = selectionCount
        self.targetEmpty = targetEmpty
        self.actionId = actionId
        self.outcome = outcome
        self.detail = detail
    }
}

public struct RegisteredScopeList: Codable, Equatable, Sendable {
    public var directoryURLStrings: [String]
    public var updatedAtEpochMs: UInt64

    public init(directoryURLStrings: [String] = [], updatedAtEpochMs: UInt64 = 0) {
        self.directoryURLStrings = directoryURLStrings
        self.updatedAtEpochMs = updatedAtEpochMs
    }
}

public final class SharedContainerStore {
    public let appGroupIdentifier: String
    private let overrideRootURL: URL?
    private let resolutionLock = NSLock()
    private var cachedResolution: SharedContainerResolution?

    public init(
        appGroupIdentifier: String = FrostClickConstants.resolvedAppGroupIdentifier(),
        overrideRootURL: URL? = nil
    ) {
        self.appGroupIdentifier = appGroupIdentifier
        self.overrideRootURL = overrideRootURL
    }

    /// Resolves the actual POSIX user home directory (`/Users/<name>`) even when called inside
    /// a sandboxed `.appex`, where `FileManager.default.homeDirectoryForCurrentUser` is redirected.
    public static func realUserHomeURL() -> URL {
        if let pw = Darwin.getpwuid(Darwin.getuid()), let cDir = pw.pointee.pw_dir {
            let path = String(cString: cDir)
            if !path.isEmpty {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    public func invalidateResolutionCache() {
        resolutionLock.lock()
        cachedResolution = nil
        resolutionLock.unlock()
    }

    public func resolveContainer(forceRefresh: Bool = false) -> SharedContainerResolution {
        if let overrideRootURL {
            return .applicationSupport(overrideRootURL)
        }

        resolutionLock.lock()
        if !forceRefresh, let cached = cachedResolution {
            resolutionLock.unlock()
            return cached
        }
        resolutionLock.unlock()

        let resolved: SharedContainerResolution
        // Only use App Group if both containerURL exists AND a real write probe succeeds (prevents EPERM on Ad-hoc builds).
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            let probeDir = groupURL.appendingPathComponent("QuickExtensions", isDirectory: true)
            if probeWritableDirectory(probeDir) {
                resolved = .appGroup(groupURL)
            } else {
                resolved = resolveApplicationSupportFallback()
            }
        } else {
            resolved = resolveApplicationSupportFallback()
        }

        resolutionLock.lock()
        cachedResolution = resolved
        resolutionLock.unlock()
        return resolved
    }

    private func resolveApplicationSupportFallback() -> SharedContainerResolution {
        let appSupportRoot = Self.realUserHomeURL()
            .appendingPathComponent("Library/Application Support/QuickExtensions", isDirectory: true)
        if probeWritableDirectory(appSupportRoot) {
            return .applicationSupport(appSupportRoot)
        }
        return .unavailable(reason: "无法写入 \(appSupportRoot.path)")
    }

    /// One-time non-destructive migration from legacy `Quick-Extensions` or `FrostClick` data folders
    /// when upgrading to `QuickExtensions` (`settings.json`, custom `templates/`, and custom `icons/`).
    @discardableResult
    public func migrateLegacyFrostClickDataIfNeeded(fromLegacyRoot explicitLegacyRoot: URL? = nil) -> Bool {
        guard let destRoot = try? containerDirectory(),
              let destSettings = try? settingsFileURL(),
              !FileManager.default.fileExists(atPath: destSettings.path) else {
            return false
        }

        let candidateLegacyRoots: [URL]
        if let explicitLegacyRoot {
            candidateLegacyRoots = [explicitLegacyRoot]
        } else {
            let home = Self.realUserHomeURL()
            candidateLegacyRoots = [
                home.appendingPathComponent("Library/Application Support/Quick-Extensions", isDirectory: true),
                home.appendingPathComponent("Library/Application Support/FrostClick", isDirectory: true),
            ]
        }

        let fm = FileManager.default
        guard let legacyRoot = candidateLegacyRoots.first(where: {
            fm.fileExists(atPath: $0.appendingPathComponent("settings.json", isDirectory: false).path)
        }) else {
            return false
        }
        let legacySettings = legacyRoot.appendingPathComponent("settings.json", isDirectory: false)

        do {
            try fm.copyItem(at: legacySettings, to: destSettings)
            for sub in ["templates", "icons"] {
                let srcSub = legacyRoot.appendingPathComponent(sub, isDirectory: true)
                let dstSub = destRoot.appendingPathComponent(sub, isDirectory: true)
                guard fm.fileExists(atPath: srcSub.path),
                      let entries = try? fm.contentsOfDirectory(at: srcSub, includingPropertiesForKeys: nil) else {
                    continue
                }
                try fm.createDirectory(at: dstSub, withIntermediateDirectories: true)
                for item in entries {
                    let target = dstSub.appendingPathComponent(item.lastPathComponent)
                    if !fm.fileExists(atPath: target.path) {
                        try? fm.copyItem(at: item, to: target)
                    }
                }
            }
            return true
        } catch {
            return false
        }
    }

    /// Removes orphaned `.tmp-*` staging files left behind by interrupted writes or crashes.
    @discardableResult
    public func sweepStaleTempFiles() -> Int {
        guard let dir = try? containerDirectory(),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return 0
        }
        var removed = 0
        for file in files where file.lastPathComponent.contains(".tmp-") {
            if (try? FileManager.default.removeItem(at: file)) != nil {
                removed += 1
            }
        }
        return removed
    }

    private func probeWritableDirectory(_ dir: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let probeFile = dir.appendingPathComponent(".write-probe-\(ProcessInfo.processInfo.processIdentifier)")
            try Data("ok".utf8).write(to: probeFile, options: [.atomic])
            try? FileManager.default.removeItem(at: probeFile)
            return true
        } catch {
            return false
        }
    }

    public func containerDirectory() throws -> URL {
        switch resolveContainer() {
        case let .appGroup(url):
            let root = url.appendingPathComponent("QuickExtensions", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        case let .applicationSupport(root):
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        case let .unavailable(reason):
            throw FrostClickErrorDTO.local(
                "PERMISSION_DENIED",
                zh: "共享配置存储目录不可用。",
                recoveryZh: "请检查应用支持目录权限。",
                en: "Shared configuration container is unavailable.",
                recoveryEn: "Verify directory write permissions.",
                detail: reason
            )
        }
    }

    public func settingsFileURL() throws -> URL {
        try containerDirectory().appendingPathComponent("settings.json", isDirectory: false)
    }

    public func cutClipboardFileURL() throws -> URL {
        try containerDirectory().appendingPathComponent("cut_clipboard.json", isDirectory: false)
    }

    public func templatesDirectoryURL() throws -> URL {
        let dir = try containerDirectory().appendingPathComponent("templates", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public func iconsDirectoryURL() throws -> URL {
        let dir = try containerDirectory().appendingPathComponent("icons", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public func menuIconsDirectoryURL() throws -> URL {
        let dir = try containerDirectory().appendingPathComponent("menu-icons", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public func snapshotFileURL() throws -> URL {
        try containerDirectory().appendingPathComponent("snapshot.json", isDirectory: false)
    }

    public func scopesFileURL() throws -> URL {
        try containerDirectory().appendingPathComponent("scopes.json", isDirectory: false)
    }

    public func telemetryFileURL() throws -> URL {
        try containerDirectory().appendingPathComponent("probe_events.json", isDirectory: false)
    }

    public func requestsDirectoryURL() throws -> URL {
        let dir = try containerDirectory().appendingPathComponent("requests", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public func claimedDirectoryURL() throws -> URL {
        let dir = try containerDirectory().appendingPathComponent("claimed", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public func readSettings() -> FrostClickSettings? {
        guard let url = try? settingsFileURL(),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(FrostClickSettings.self, from: data)
    }

    public func settingsModificationDate() -> Date? {
        guard let url = try? settingsFileURL(),
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return nil
        }
        return attrs[.modificationDate] as? Date
    }

    public func writeSettingsAtomically(_ settings: FrostClickSettings) throws {
        let url = try settingsFileURL()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try atomicReplace(data: data, destination: url)
    }

    public func readCutClipboard() -> CutClipboardState? {
        guard let url = try? cutClipboardFileURL(),
              let data = try? Data(contentsOf: url),
              let state = try? JSONDecoder().decode(CutClipboardState.self, from: data) else {
            return nil
        }
        if state.isExpired() || state.filePaths.isEmpty {
            return nil
        }
        return state
    }

    public func writeCutClipboardAtomically(_ state: CutClipboardState?) throws {
        let url = try cutClipboardFileURL()
        guard let state, !state.filePaths.isEmpty else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        let data = try JSONEncoder().encode(state)
        try atomicReplace(data: data, destination: url)
    }

    public func readSnapshot() -> ConfigSnapshotDTO? {
        guard let url = try? snapshotFileURL(),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(ConfigSnapshotDTO.self, from: data)
    }

    public func writeSnapshotAtomically(_ snapshot: ConfigSnapshotDTO) throws {
        let url = try snapshotFileURL()
        let data = try JSONEncoder().encode(snapshot)
        try atomicReplace(data: data, destination: url)
    }

    public func readRegisteredScopes() -> RegisteredScopeList {
        guard let url = try? scopesFileURL(),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode(RegisteredScopeList.self, from: data) else {
            return RegisteredScopeList()
        }
        return list
    }

    public func writeRegisteredScopesAtomically(_ list: RegisteredScopeList) throws {
        let url = try scopesFileURL()
        let data = try JSONEncoder().encode(list)
        try atomicReplace(data: data, destination: url)
    }

    public func readTelemetryEvents() -> [ProbeTelemetryEvent] {
        guard let url = try? telemetryFileURL(),
              let data = try? Data(contentsOf: url),
              let events = try? JSONDecoder().decode([ProbeTelemetryEvent].self, from: data) else {
            return []
        }
        return events
    }

    public func appendTelemetryEvent(_ event: ProbeTelemetryEvent) {
        guard let url = try? telemetryFileURL() else { return }
        var existing = readTelemetryEvents()
        existing.insert(event, at: 0)
        if existing.count > FrostClickConstants.maxTelemetryEvents {
            existing = Array(existing.prefix(FrostClickConstants.maxTelemetryEvents))
        }
        if let data = try? JSONEncoder().encode(existing) {
            try? atomicReplace(data: data, destination: url)
        }
    }

    public func clearTelemetryEvents() {
        guard let url = try? telemetryFileURL() else { return }
        if let data = try? JSONEncoder().encode([ProbeTelemetryEvent]()) {
            try? atomicReplace(data: data, destination: url)
        }
    }

    public func atomicReplace(data: Data, destination: URL) throws {
        let dir = destination.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let tmp = dir.appendingPathComponent(".\(destination.lastPathComponent).tmp-\(UUID().uuidString)")
        try data.write(to: tmp, options: [.atomic])
        _ = try FileManager.default.replaceItemAt(destination, withItemAt: tmp, backupItemName: nil, options: [])
    }
}
