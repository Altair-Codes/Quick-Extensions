import Cocoa
import FinderSync

/// Immutable payload bound to each NSMenuItem inside `menu(for:)` so switching
/// Finder windows never mixes targets across instances or callbacks.
private final class CapturedMenuPayload: NSObject {
    let actionId: String
    let revision: UInt64
    let context: MenuContextDTO
    let targetURLStrings: [String]
    let containerURLString: String?

    init(
        actionId: String,
        revision: UInt64,
        context: MenuContextDTO,
        targetURLStrings: [String],
        containerURLString: String?
    ) {
        self.actionId = actionId
        self.revision = revision
        self.context = context
        self.targetURLStrings = targetURLStrings
        self.containerURLString = containerURLString
    }
}

final class FinderSyncController: FIFinderSync {
    private let store = SharedContainerStore()
    private lazy var queue = RequestHandoffQueue(store: store)
    private var cachedSnapshot: ConfigSnapshotDTO = .defaultProbeSnapshot()
    private var observerToken: NSObjectProtocol?

    override init() {
        super.init()
        refreshFromSharedContainer()

        observerToken = DistributedNotificationCenter.default().addObserver(
            forName: FrostClickConstants.configUpdatedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshFromSharedContainer()
        }
    }

    deinit {
        if let observerToken {
            DistributedNotificationCenter.default().removeObserver(observerToken)
        }
    }

    private func refreshFromSharedContainer() {
        if let snapshot = store.readSnapshot() {
            cachedSnapshot = snapshot
        }
        let scopes = store.readRegisteredScopes()
        let urls = Set(scopes.directoryURLStrings.compactMap { URL(string: $0) })
        FIFinderSyncController.default().directoryURLs = urls
    }

    override func beginObservingDirectory(at url: URL) {
        // Only record sanitized presence, never raw private paths.
        store.appendTelemetryEvent(ProbeTelemetryEvent(
            source: "finderSync",
            menuKind: "beginObserving",
            targetKind: "scope",
            selectionCount: 0,
            targetEmpty: url.path.isEmpty,
            outcome: "observed"
        ))
    }

    override func endObservingDirectory(at url: URL) {
        // No-op; keep Finder responsive.
    }

    override var toolbarItemName: String {
        FrostClickLocalization.brandName(for: FrostClickLocalization.currentSystemPreference())
    }

    override var toolbarItemToolTip: String {
        FrostClickLocalization.currentSystemPreference() == .en
            ? "FrostClick quick actions"
            : "霜键快捷操作"
    }

    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "cursorarrow.click.2", accessibilityDescription: toolbarItemName)
            ?? NSImage(named: NSImage.actionTemplateName)
            ?? NSImage()
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        // Refresh lazily in case host wrote a newer snapshot without notification delivery.
        if let latest = store.readSnapshot(), latest.revision != cachedSnapshot.revision {
            cachedSnapshot = latest
        }

        let controller = FIFinderSyncController.default()
        let targetedURL = controller.targetedURL()
        let selectedURLs = controller.selectedItemURLs() ?? []

        let (context, targetStrings, containerString) = buildContext(
            menuKind: menuKind,
            targetedURL: targetedURL,
            selectedURLs: selectedURLs
        )

        store.appendTelemetryEvent(ProbeTelemetryEvent(
            source: menuKind == .toolbarItemMenu ? "finderToolbar" : "finderSync",
            menuKind: describeMenuKind(menuKind),
            targetKind: describeTargetKind(context.targetKind),
            selectionCount: context.selectionCount,
            targetEmpty: targetStrings.isEmpty && containerString == nil,
            outcome: "menuRequested"
        ))

        let menu = NSMenu(title: FrostClickLocalization.brandName(for: cachedSnapshot.locale))

        switch FrostClickFFIBridge.buildMenu(snapshot: cachedSnapshot, context: context) {
        case let .success(model):
            for node in model.items {
                menu.addItem(makeMenuItem(
                    from: node,
                    revision: model.revision,
                    context: context,
                    targetStrings: targetStrings,
                    containerString: containerString
                ))
            }
        case let .failure(error):
            let errItem = NSMenuItem(
                title: FrostClickLocalization.localizedMessage(for: error, preference: cachedSnapshot.locale),
                action: nil,
                keyEquivalent: ""
            )
            errItem.isEnabled = false
            menu.addItem(errItem)
        }

        return menu
    }

    private func makeMenuItem(
        from node: MenuNodeDTO,
        revision: UInt64,
        context: MenuContextDTO,
        targetStrings: [String],
        containerString: String?
    ) -> NSMenuItem {
        let item = NSMenuItem(title: node.label, action: nil, keyEquivalent: "")
        item.isEnabled = node.enabled

        if !node.children.isEmpty {
            let sub = NSMenu(title: node.label)
            for child in node.children {
                sub.addItem(makeMenuItem(
                    from: child,
                    revision: revision,
                    context: context,
                    targetStrings: targetStrings,
                    containerString: containerString
                ))
            }
            item.submenu = sub
            return item
        }

        if let actionId = node.actionId, node.enabled {
            item.target = self
            item.action = #selector(handleMenuAction(_:))
            item.representedObject = CapturedMenuPayload(
                actionId: actionId,
                revision: revision,
                context: context,
                targetURLStrings: targetStrings,
                containerURLString: containerString
            )
        }
        return item
    }

    @objc private func handleMenuAction(_ sender: NSMenuItem) {
        guard let payload = sender.representedObject as? CapturedMenuPayload else { return }

        let requestId = UUID().uuidString
        let nowMs = UInt64(Date().timeIntervalSince1970 * 1000)
        let request = ActionRequestDTO(
            requestId: requestId,
            expectedRevision: payload.revision,
            actionId: payload.actionId,
            context: payload.context,
            issuedAtEpochMs: nowMs,
            nowEpochMs: nowMs,
            maxAgeMs: FrostClickConstants.requestMaxAgeMs
        )
        let envelope = HandoffEnvelope(
            request: request,
            targetURLStrings: payload.targetURLStrings,
            containerURLString: payload.containerURLString
        )

        do {
            try queue.enqueue(envelope)
        } catch {
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "finderSync",
                menuKind: "click",
                targetKind: describeTargetKind(payload.context.targetKind),
                selectionCount: payload.context.selectionCount,
                targetEmpty: payload.targetURLStrings.isEmpty,
                actionId: payload.actionId,
                outcome: "enqueueFailed",
                detail: error.localizedDescription
            ))
            return
        }

        // Notify running host first, then probe NSWorkspace URL wake-up (carrying ONLY UUID).
        DistributedNotificationCenter.default().postNotificationName(
            FrostClickConstants.handoffRequestedNotification,
            object: requestId,
            userInfo: nil,
            deliverImmediately: true
        )

        var components = URLComponents()
        components.scheme = FrostClickConstants.urlScheme
        components.host = FrostClickConstants.handoffHost
        components.queryItems = [URLQueryItem(name: "id", value: requestId)]

        guard let handoffURL = components.url else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false

        NSWorkspace.shared.open(handoffURL, configuration: config) { [weak self] _, openError in
            let outcome = openError == nil ? "handoffUrlOpened" : "handoffUrlFailed"
            self?.store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "finderSync",
                menuKind: "click",
                targetKind: self?.describeTargetKind(payload.context.targetKind) ?? "unknown",
                selectionCount: payload.context.selectionCount,
                targetEmpty: payload.targetURLStrings.isEmpty,
                actionId: payload.actionId,
                outcome: outcome,
                detail: openError?.localizedDescription
            ))
        }
    }

    private func buildContext(
        menuKind: FIMenuKind,
        targetedURL: URL?,
        selectedURLs: [URL]
    ) -> (MenuContextDTO, [String], String?) {
        let source: MenuSourceDTO = (menuKind == .toolbarItemMenu) ? .finderToolbar : .finderSync

        if menuKind == .contextualMenuForContainer {
            if let container = targetedURL {
                let writable = FileManager.default.isWritableFile(atPath: container.path)
                let ctx = MenuContextDTO(
                    source: source,
                    targetKind: .containerEmpty,
                    selectionCount: 0,
                    itemKinds: [],
                    capabilities: ContextCapabilitiesDTO(canWrite: writable, terminalAvailable: true, maxSubmenuDepth: 2)
                )
                return (ctx, [], container.absoluteString)
            }
            let ctx = MenuContextDTO(
                source: source,
                targetKind: .noTarget,
                selectionCount: 0,
                itemKinds: [],
                capabilities: ContextCapabilitiesDTO(canWrite: false, terminalAvailable: true, maxSubmenuDepth: 2)
            )
            return (ctx, [], nil)
        }

        let effectiveItems: [URL]
        if !selectedURLs.isEmpty {
            effectiveItems = selectedURLs
        } else if let targetedURL, menuKind == .contextualMenuForItems {
            effectiveItems = [targetedURL]
        } else {
            effectiveItems = []
        }

        if effectiveItems.isEmpty {
            if let container = targetedURL {
                let writable = FileManager.default.isWritableFile(atPath: container.path)
                let ctx = MenuContextDTO(
                    source: source,
                    targetKind: .containerEmpty,
                    selectionCount: 0,
                    itemKinds: [],
                    capabilities: ContextCapabilitiesDTO(canWrite: writable, terminalAvailable: true, maxSubmenuDepth: 2)
                )
                return (ctx, [], container.absoluteString)
            }
            let ctx = MenuContextDTO(
                source: source,
                targetKind: .noTarget,
                selectionCount: 0,
                itemKinds: [],
                capabilities: ContextCapabilitiesDTO(canWrite: false, terminalAvailable: true, maxSubmenuDepth: 2)
            )
            return (ctx, [], nil)
        }

        let itemKinds: [ItemKindDTO] = effectiveItems.map { classifyItemKind($0) }
        let targetKind: TargetKindDTO
        let canWrite: Bool

        if effectiveItems.count == 1 {
            if itemKinds[0] == .folder {
                targetKind = .singleFolder
                canWrite = FileManager.default.isWritableFile(atPath: effectiveItems[0].path)
            } else {
                targetKind = .singleFile
                canWrite = false
            }
        } else {
            targetKind = .multiSelect
            canWrite = false
        }

        let containerString = targetedURL?.absoluteString
            ?? effectiveItems.first?.deletingLastPathComponent().absoluteString
        let ctx = MenuContextDTO(
            source: source,
            targetKind: targetKind,
            selectionCount: effectiveItems.count,
            itemKinds: itemKinds,
            capabilities: ContextCapabilitiesDTO(canWrite: canWrite, terminalAvailable: true, maxSubmenuDepth: 2)
        )
        return (ctx, effectiveItems.map(\.absoluteString), containerString)
    }

    private func classifyItemKind(_ url: URL) -> ItemKindDTO {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            // Treat .app bundles as files for opening; regular folders as folders.
            if url.pathExtension.lowercased() == "app" {
                return .file
            }
            return .folder
        }
        return .file
    }

    private func describeMenuKind(_ kind: FIMenuKind) -> String {
        switch kind {
        case .contextualMenuForItems: return "contextualMenuForItems"
        case .contextualMenuForContainer: return "contextualMenuForContainer"
        case .contextualMenuForSidebar: return "contextualMenuForSidebar"
        case .toolbarItemMenu: return "toolbarItemMenu"
        @unknown default: return "unknown"
        }
    }

    private func describeTargetKind(_ kind: TargetKindDTO) -> String {
        switch kind {
        case .containerEmpty: return "containerEmpty"
        case .singleFolder: return "singleFolder"
        case .singleFile: return "singleFile"
        case .multiSelect: return "multiSelect"
        case .noTarget: return "noTarget"
        case .unknown(let raw): return "unknown(\(raw))"
        }
    }
}
