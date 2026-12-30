import Foundation
import Darwin

/// Wire payload persisted per request (`requests/<uuid>.json`) by Finder Sync
/// and claimed atomically via `rename()` into `claimed/<uuid>.json` by the host app.
public struct HandoffEnvelope: Codable, Equatable, Sendable {
    public let request: ActionRequestDTO?
    public let command: ExtensionHandoffCommand?
    public let targetURLStrings: [String]
    public let containerURLString: String?

    public init(
        request: ActionRequestDTO,
        targetURLStrings: [String],
        containerURLString: String?
    ) {
        self.request = request
        self.command = nil
        self.targetURLStrings = targetURLStrings
        self.containerURLString = containerURLString
    }

    public init(command: ExtensionHandoffCommand) {
        self.request = nil
        self.command = command
        self.targetURLStrings = command.targetPaths.map { URL(fileURLWithPath: $0).absoluteString }
        self.containerURLString = command.containerPath.map { URL(fileURLWithPath: $0).absoluteString }
    }

    public var resolvedRequestId: String {
        command?.requestId ?? request?.requestId ?? ""
    }

    public var resolvedIssuedAtMs: UInt64 {
        command?.issuedAtEpochMs ?? request?.issuedAtEpochMs ?? 0
    }

    public var resolvedMaxAgeMs: UInt64 {
        command?.maxAgeMs ?? request?.maxAgeMs ?? FrostClickConstants.requestMaxAgeMs
    }
}

public final class RequestHandoffQueue {
    private let store: SharedContainerStore

    public init(store: SharedContainerStore) {
        self.store = store
    }

    /// Enqueues a single immutable request file atomically using `.tmp` + `rename`.
    public func enqueue(_ envelope: HandoffEnvelope) throws {
        let reqId = envelope.resolvedRequestId
        let reqDir = try store.requestsDirectoryURL()
        let finalURL = reqDir.appendingPathComponent("\(reqId).json")
        let tmpURL = reqDir.appendingPathComponent(".\(reqId).tmp-\(UUID().uuidString)")
        let data = try JSONEncoder().encode(envelope)
        try data.write(to: tmpURL)
        if Darwin.rename(tmpURL.path, finalURL.path) != 0 {
            let err = errno
            try? FileManager.default.removeItem(at: tmpURL)
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(err))
        }
    }

    public func enqueueCommand(_ command: ExtensionHandoffCommand) throws {
        try enqueue(HandoffEnvelope(command: command))
    }

    public func isRequestPending(requestId: String) -> Bool {
        guard let reqDir = try? store.requestsDirectoryURL() else { return false }
        return FileManager.default.fileExists(atPath: reqDir.appendingPathComponent("\(requestId).json").path)
    }

    /// Atomically claims a pending request via `rename`. A second call for the same ID fails (`STALE_REQUEST`).
    public func claim(requestId: String, now: Date = Date()) -> Result<HandoffEnvelope, FrostClickErrorDTO> {
        guard UUID(uuidString: requestId) != nil else {
            return .failure(.local(
                "INVALID_INPUT",
                zh: "无效的请求标识符。",
                recoveryZh: "请从 Finder 右键菜单重新触发。",
                en: "Invalid request identifier.",
                recoveryEn: "Trigger the action again from Finder."
            ))
        }

        guard let reqDir = try? store.requestsDirectoryURL(),
              let claimedDir = try? store.claimedDirectoryURL() else {
            return .failure(.local(
                "PERMISSION_DENIED",
                zh: "无法访问共享队列目录。",
                recoveryZh: "请检查共享存储权限。",
                en: "Unable to access shared handoff queue.",
                recoveryEn: "Check shared storage permissions."
            ))
        }

        let src = reqDir.appendingPathComponent("\(requestId).json")
        let dst = claimedDir.appendingPathComponent("\(requestId).json")

        if Darwin.rename(src.path, dst.path) != 0 {
            return .failure(.local(
                "STALE_REQUEST",
                zh: "请求不存在或已被处理，拒绝重复执行。",
                recoveryZh: "请在 Finder 中重新右键点击。",
                en: "Request missing or already claimed; replay blocked.",
                recoveryEn: "Re-open the context menu in Finder."
            ))
        }

        defer {
            try? FileManager.default.removeItem(at: dst)
        }

        guard let data = try? Data(contentsOf: dst),
              let envelope = try? JSONDecoder().decode(HandoffEnvelope.self, from: data) else {
            return .failure(.local(
                "CORRUPT_CONFIG",
                zh: "请求数据损坏，已丢弃。",
                recoveryZh: "请重试操作。",
                en: "Handoff request payload corrupted and discarded.",
                recoveryEn: "Retry the action."
            ))
        }

        let nowMs = UInt64(now.timeIntervalSince1970 * 1000)
        let issuedAt = envelope.resolvedIssuedAtMs
        let maxAge = envelope.resolvedMaxAgeMs
        if nowMs < issuedAt || (nowMs - issuedAt) > maxAge {
            return .failure(.local(
                "STALE_REQUEST",
                zh: "操作请求已超过 30 秒有效期，已拒绝执行。",
                recoveryZh: "请在 Finder 中重新触发。",
                en: "Handoff request exceeded the 30-second window and was rejected.",
                recoveryEn: "Trigger the action again from Finder."
            ))
        }

        return .success(envelope)
    }

    public func pendingRequestIDs() -> [String] {
        guard let reqDir = try? store.requestsDirectoryURL(),
              let files = try? FileManager.default.contentsOfDirectory(at: reqDir, includingPropertiesForKeys: nil) else {
            return []
        }
        return files
            .filter { $0.pathExtension == "json" && !$0.lastPathComponent.hasPrefix(".") }
            .map { $0.deletingPathExtension().lastPathComponent }
            .filter { UUID(uuidString: $0) != nil }
            .sorted()
    }

    /// Cleans expired/orphan files at host launch without replaying write requests.
    @discardableResult
    public func sweepExpiredRequests(now: Date = Date()) -> Int {
        var removed = 0
        let nowMs = UInt64(now.timeIntervalSince1970 * 1000)

        if let claimedDir = try? store.claimedDirectoryURL(),
           let claimedFiles = try? FileManager.default.contentsOfDirectory(at: claimedDir, includingPropertiesForKeys: nil) {
            for url in claimedFiles {
                if (try? FileManager.default.removeItem(at: url)) != nil {
                    removed += 1
                }
            }
        }

        guard let reqDir = try? store.requestsDirectoryURL(),
              let files = try? FileManager.default.contentsOfDirectory(at: reqDir, includingPropertiesForKeys: nil) else {
            return removed
        }

        for url in files {
            if url.lastPathComponent.hasPrefix(".") {
                if (try? FileManager.default.removeItem(at: url)) != nil {
                    removed += 1
                }
                continue
            }
            guard let data = try? Data(contentsOf: url),
                  let env = try? JSONDecoder().decode(HandoffEnvelope.self, from: data) else {
                if (try? FileManager.default.removeItem(at: url)) != nil {
                    removed += 1
                }
                continue
            }
            let issuedAt = env.resolvedIssuedAtMs
            let maxAge = env.resolvedMaxAgeMs
            if nowMs < issuedAt || (nowMs - issuedAt) > maxAge {
                if (try? FileManager.default.removeItem(at: url)) != nil {
                    removed += 1
                }
            }
        }
        return removed
    }
}

/// Zero-CPU kernel (`kqueue`) file-system watcher for the `requests/` directory.
/// Ensures handoff commands written by the sandboxed Finder Sync extension are consumed promptly
/// even if distributed notifications or URL open events are delayed or suppressed.
public final class RequestsDirectoryWatcher {
    private var source: DispatchSourceFileSystemObject?
    private let queue = DispatchQueue(label: "com.altair.quickextensions.requests-watcher", qos: .userInitiated)

    public init() {}

    deinit {
        stop()
    }

    public func start(directoryURL: URL, onWrite: @escaping @Sendable () -> Void) {
        stop()
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let fd = Darwin.open(directoryURL.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename],
            queue: queue
        )
        src.setEventHandler {
            onWrite()
        }
        src.setCancelHandler {
            Darwin.close(fd)
        }
        src.resume()
        self.source = src
    }

    public func stop() {
        source?.cancel()
        source = nil
    }
}
