import AppKit
import FinderSync
import Foundation
import Observation

@MainActor
@Observable
final class ProbeAppState {
    var rustVersionText: String = "读取中…"
    var extensionEnabled: Bool?
    var containerResolution: SharedContainerResolution = .unavailable(reason: "未检测")
    var snapshot: ConfigSnapshotDTO = .defaultProbeSnapshot()
    var authorizedScopes: [AuthorizedScopeEntry] = []
    var primaryApp: AuthorizedAppEntry?
    var telemetryEvents: [ProbeTelemetryEvent] = []
    var lastStatusMessage: String = "就绪（T00 + T01 探针模式）"
    var lastErrorMessage: String?
    var isMarkdownEnabled: Bool = true
    var serviceSelectedURLs: [URL] = []

    @ObservationIgnored
    private let store: SharedContainerStore
    @ObservationIgnored
    private let queue: RequestHandoffQueue
    @ObservationIgnored
    private let bookmarkManager: ScopeBookmarkManager
    @ObservationIgnored
    private let executor: ProbeActionExecutor
    @ObservationIgnored
    private var notificationObserver: NSObjectProtocol?

    init() {
        let store = SharedContainerStore()
        let bookmarkManager = ScopeBookmarkManager()
        self.store = store
        self.queue = RequestHandoffQueue(store: store)
        self.bookmarkManager = bookmarkManager
        self.executor = ProbeActionExecutor(bookmarkManager: bookmarkManager)

        loadRustVersion()
        refreshIntegrationStatus()
        loadPrivateConfigAndSyncSnapshot()
        _ = queue.sweepExpiredRequests()
        consumePendingQueueIfNeeded()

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
                    self?.consumePendingQueueIfNeeded()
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
        telemetryEvents = store.readTelemetryEvents()
    }

    func loadPrivateConfigAndSyncSnapshot() {
        bookmarkManager.load()
        authorizedScopes = bookmarkManager.scopes
        primaryApp = bookmarkManager.apps.first(where: { $0.id == "primaryApp" })

        if let mdAction = snapshot.actions.first(where: { $0.id == "new.md" }) {
            isMarkdownEnabled = mdAction.enabled
        }
        syncSnapshotToAppGroup()
    }

    func toggleMarkdownAction(_ enabled: Bool) {
        isMarkdownEnabled = enabled
        if let idx = snapshot.actions.firstIndex(where: { $0.id == "new.md" }) {
            snapshot.actions[idx].enabled = enabled
        }
        snapshot.revision += 1
        syncSnapshotToAppGroup()
        lastStatusMessage = enabled ? "已开启 Markdown 新建动作（revision=\(snapshot.revision)）" : "已关闭 Markdown 新建动作（revision=\(snapshot.revision)）"
    }

    func authorizeTestFolder() {
        guard let result = bookmarkManager.pickAuthorizedFolder() else { return }
        switch result {
        case let .success(entry):
            authorizedScopes = bookmarkManager.scopes
            syncSnapshotToAppGroup()
            lastStatusMessage = "已授权目录「\(entry.displayName)」，并已同步至 Finder Sync 监控列表。"
            lastErrorMessage = nil
        case let .failure(err):
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
        }
    }

    func removeScope(id: String) {
        bookmarkManager.removeScope(id: id)
        authorizedScopes = bookmarkManager.scopes
        syncSnapshotToAppGroup()
        lastStatusMessage = "已移除目录授权（未修改磁盘上的任何文件）。"
    }

    func createProbeFixtureTree(scopeId: String) {
        switch bookmarkManager.createProbeFixtureTree(inside: scopeId) {
        case let .success(msg):
            lastStatusMessage = msg
            lastErrorMessage = nil
        case let .failure(err):
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
        }
    }

    func choosePrimaryEditor() {
        guard let result = bookmarkManager.pickPrimaryEditorApp() else { return }
        switch result {
        case let .success(entry):
            primaryApp = entry
            snapshot.revision += 1
            syncSnapshotToAppGroup()
            lastStatusMessage = "已绑定常用编辑器「\(entry.displayName)」（revision=\(snapshot.revision)）。"
            lastErrorMessage = nil
        case let .failure(err):
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
        }
    }

    func openExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    func clearTelemetry() {
        store.clearTelemetryEvents()
        telemetryEvents = []
        lastStatusMessage = "已清空探针日志。"
    }

    func handleHandoffURL(_ url: URL) {
        guard url.scheme == FrostClickConstants.urlScheme,
              url.host == FrostClickConstants.handoffHost,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let requestId = components.queryItems?.first(where: { $0.name == "id" })?.value else {
            lastErrorMessage = "忽略无效的外部 URL（仅允许 frostclick://handoff?id=<UUID>）。"
            return
        }
        processRequest(id: requestId)
    }

    func handleSystemServiceURLs(_ urls: [URL]) {
        serviceSelectedURLs = urls
        store.appendTelemetryEvent(ProbeTelemetryEvent(
            source: "service",
            menuKind: "NSServices",
            targetKind: urls.count > 1 ? "multiSelect" : "singleItem",
            selectionCount: urls.count,
            targetEmpty: urls.isEmpty,
            outcome: "serviceReceived"
        ))
        telemetryEvents = store.readTelemetryEvents()
        lastStatusMessage = "系统服务已接收 \(urls.count) 个目标（NSServices 通道正常）。"
        NSApp.activate(ignoringOtherApps: true)
    }

    func manualRunAction(actionId: String, on urls: [URL]) {
        guard !urls.isEmpty else {
            lastErrorMessage = "请先选择或拖入一个目标文件/文件夹。"
            return
        }
        var isDir: ObjCBool = false
        let kinds: [ItemKindDTO] = urls.map { url in
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue,
               url.pathExtension.lowercased() != "app" {
                return .folder
            }
            return .file
        }
        let targetKind: TargetKindDTO
        if urls.count == 1 {
            targetKind = kinds[0] == .folder ? .singleFolder : .singleFile
        } else {
            targetKind = .multiSelect
        }

        let nowMs = UInt64(Date().timeIntervalSince1970 * 1000)
        let ctx = MenuContextDTO(
            source: .menuBar,
            targetKind: targetKind,
            selectionCount: urls.count,
            itemKinds: kinds,
            capabilities: ContextCapabilitiesDTO(canWrite: true, terminalAvailable: true, maxSubmenuDepth: 2)
        )
        let request = ActionRequestDTO(
            requestId: UUID().uuidString,
            expectedRevision: snapshot.revision,
            actionId: actionId,
            context: ctx,
            issuedAtEpochMs: nowMs,
            nowEpochMs: nowMs
        )
        let envelope = HandoffEnvelope(
            request: request,
            targetURLStrings: urls.map(\.absoluteString),
            containerURLString: urls.first?.deletingLastPathComponent().absoluteString
        )

        executeEnvelope(envelope)
    }

    func pickManualTargetAndRun(actionId: String) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = (actionId == "copy.path")
        panel.prompt = "执行动作"
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        // Grant temporary bookmark if needed so sandboxed manual pick works immediately.
        for url in panel.urls {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                _ = bookmarkManager.addScopeFolder(url)
            } else {
                _ = bookmarkManager.addScopeFolder(url.deletingLastPathComponent())
            }
        }
        authorizedScopes = bookmarkManager.scopes
        syncSnapshotToAppGroup()
        manualRunAction(actionId: actionId, on: panel.urls)
    }

    private func consumePendingQueueIfNeeded() {
        for id in queue.pendingRequestIDs() {
            processRequest(id: id)
        }
    }

    private func processRequest(id: String) {
        switch queue.claim(requestId: id) {
        case let .success(envelope):
            executeEnvelope(envelope)
        case let .failure(err):
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "host",
                menuKind: "claim",
                targetKind: "unknown",
                selectionCount: 0,
                targetEmpty: true,
                outcome: "claimFailed:\(err.code)"
            ))
            telemetryEvents = store.readTelemetryEvents()
        }
    }

    private func executeEnvelope(_ envelope: HandoffEnvelope) {
        let snapshotCopy = snapshot
        let outcome = executor.execute(
            envelope: envelope,
            latestSnapshot: snapshotCopy,
            onOpenSettings: {
                NSApp.activate(ignoringOtherApps: true)
            },
            onChooseTarget: { [weak self] in
                self?.pickManualTargetAndRun(actionId: "copy.path")
            }
        )

        switch outcome {
        case let .success(summary):
            lastStatusMessage = summary.message
            lastErrorMessage = nil
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "host",
                menuKind: "execute",
                targetKind: "\(envelope.request.context.targetKind)",
                selectionCount: envelope.request.context.selectionCount,
                targetEmpty: envelope.targetURLStrings.isEmpty,
                actionId: envelope.request.actionId,
                outcome: "executed"
            ))
        case let .failure(err):
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "host",
                menuKind: "execute",
                targetKind: "\(envelope.request.context.targetKind)",
                selectionCount: envelope.request.context.selectionCount,
                targetEmpty: envelope.targetURLStrings.isEmpty,
                actionId: envelope.request.actionId,
                outcome: "failed:\(err.code)"
            ))
        }
        telemetryEvents = store.readTelemetryEvents()
    }

    private func syncSnapshotToAppGroup() {
        if let app = primaryApp {
            snapshot.apps = [
                AppDefDTO(
                    id: "primaryApp",
                    label: app.displayName,
                    accepts: [.folder, .file],
                    multi: false,
                    available: FileManager.default.fileExists(atPath: app.cachedPath)
                )
            ]
        } else {
            snapshot.apps = []
        }

        snapshot.favorites = authorizedScopes.map {
            FavoriteDefDTO(id: $0.id, label: $0.displayName, available: true, status: .ready)
        }

        do {
            try store.writeSnapshotAtomically(snapshot)
            let scopeURLs = bookmarkManager.resolvedScopeURLStrings()
            try store.writeRegisteredScopesAtomically(RegisteredScopeList(
                directoryURLStrings: scopeURLs,
                updatedAtEpochMs: UInt64(Date().timeIntervalSince1970 * 1000)
            ))
            DistributedNotificationCenter.default().postNotificationName(
                FrostClickConstants.configUpdatedNotification,
                object: nil,
                userInfo: nil,
                deliverImmediately: true
            )
            containerResolution = store.resolveContainer()
        } catch let err as FrostClickErrorDTO {
            containerResolution = store.resolveContainer()
            lastErrorMessage = FrostClickLocalization.localizedMessage(for: err)
        } catch {
            containerResolution = store.resolveContainer()
            lastErrorMessage = error.localizedDescription
        }
    }
}
