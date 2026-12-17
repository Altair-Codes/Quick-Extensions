import Foundation

public enum SharedContainerResolution: Equatable, Sendable {
    case appGroup(URL)
    case unavailable(reason: String)

    public var url: URL? {
        switch self {
        case let .appGroup(url): return url
        case .unavailable: return nil
        }
    }

    public var isAppGroupAvailable: Bool {
        if case .appGroup = self { return true }
        return false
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

    public init(
        appGroupIdentifier: String = FrostClickConstants.resolvedAppGroupIdentifier(),
        overrideRootURL: URL? = nil
    ) {
        self.appGroupIdentifier = appGroupIdentifier
        self.overrideRootURL = overrideRootURL
    }

    public func resolveContainer() -> SharedContainerResolution {
        if let overrideRootURL {
            return .appGroup(overrideRootURL)
        }
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            return .appGroup(url)
        }
        return .unavailable(reason: "本地 Ad-hoc 构建未包含 Apple Team Provisioning Profile，App Group (\(appGroupIdentifier)) 暂不可用；请在 mac/Config/Local.xcconfig 配置 Apple Team 并切换 *.AppGroup.entitlements 后启用。菜单栏手选与 NSServices 原型不受影响。")
    }

    private func containerDirectory() throws -> URL {
        switch resolveContainer() {
        case let .appGroup(url):
            let root = url.appendingPathComponent("FrostClick", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        case let .unavailable(reason):
            throw FrostClickErrorDTO.local(
                "PERMISSION_DENIED",
                zh: "共享 App Group 容器不可用。",
                recoveryZh: "请检查签名身份与 App Group 配置。",
                en: "App Group shared container is unavailable.",
                recoveryEn: "Verify code signing and App Group configuration.",
                detail: reason
            )
        }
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
