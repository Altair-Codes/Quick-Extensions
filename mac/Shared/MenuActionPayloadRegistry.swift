import Foundation

/// Immutable action template captured while building Finder menus.
/// Generates a fresh `ExtensionHandoffCommand` UUID and timestamp on each click
/// so repeated clicks on the same menu generation are never rejected as replays.
public struct MenuPayloadTemplate: Equatable, Sendable {
    public let commandKind: ExtensionCommandKind
    public let payloadId: String?
    public let extraParam: String?
    public let targetPaths: [String]
    public let containerPath: String?

    public init(
        commandKind: ExtensionCommandKind,
        payloadId: String? = nil,
        extraParam: String? = nil,
        targetPaths: [String] = [],
        containerPath: String? = nil
    ) {
        self.commandKind = commandKind
        self.payloadId = payloadId
        self.extraParam = extraParam
        self.targetPaths = targetPaths
        self.containerPath = containerPath
    }

    public func makeCommand(now: Date = Date()) -> ExtensionHandoffCommand {
        ExtensionHandoffCommand(
            requestId: UUID().uuidString,
            issuedAtEpochMs: UInt64(now.timeIntervalSince1970 * 1000),
            maxAgeMs: FrostClickConstants.requestMaxAgeMs,
            commandKind: commandKind,
            payloadId: payloadId,
            extraParam: extraParam,
            targetPaths: targetPaths,
            containerPath: containerPath
        )
    }
}

/// Thread-safe two-generation registry keyed by integer `NSMenuItem.tag` (primary) and `title` (fallback).
/// FinderSync XPC drops `NSMenuItem.representedObject` across process boundaries while preserving `tag` and `title`.
public final class MenuActionPayloadRegistry {
    private let lock = NSLock()
    private var nextTag: Int = 100
    private var currentByTag: [Int: MenuPayloadTemplate] = [:]
    private var previousByTag: [Int: MenuPayloadTemplate] = [:]
    private var currentByTitle: [String: MenuPayloadTemplate] = [:]
    private var previousByTitle: [String: MenuPayloadTemplate] = [:]

    public init() {}

    public func beginMenuGeneration() {
        lock.lock()
        previousByTag = currentByTag
        previousByTitle = currentByTitle
        currentByTag.removeAll(keepingCapacity: true)
        currentByTitle.removeAll(keepingCapacity: true)
        lock.unlock()
    }

    @discardableResult
    public func register(title: String, template: MenuPayloadTemplate) -> Int {
        lock.lock()
        if nextTag > 1_000_000_000 {
            nextTag = 100
        }
        let assignedTag = nextTag
        nextTag += 1
        currentByTag[assignedTag] = template
        currentByTitle[title] = template
        lock.unlock()
        return assignedTag
    }

    public func resolve(tag: Int, title: String) -> MenuPayloadTemplate? {
        lock.lock()
        defer { lock.unlock() }
        if tag > 0 {
            if let hit = currentByTag[tag] { return hit }
            if let hit = previousByTag[tag] { return hit }
        }
        if !title.isEmpty {
            if let hit = currentByTitle[title] { return hit }
            if let hit = previousByTitle[title] { return hit }
        }
        return nil
    }
}
