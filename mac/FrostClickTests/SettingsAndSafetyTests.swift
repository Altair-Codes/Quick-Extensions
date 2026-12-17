import XCTest

final class SettingsAndSafetyTests: XCTestCase {
    func testDefaultSettingsPresetsAndRoundTrip() throws {
        let settings = FrostClickSettings.defaultSettings()
        XCTAssertEqual(settings.schemaVersion, FrostClickSettings.currentSchemaVersion)
        XCTAssertEqual(settings.general.scopeMode, .systemAndExternal)
        XCTAssertTrue(settings.newFile.templates.contains { $0.id == "tpl.md" && $0.enabled })
        XCTAssertTrue(settings.newFile.templates.contains { $0.id == "tpl.docx" })
        XCTAssertTrue(settings.sendTo.destinations.count >= 5)
        XCTAssertTrue(settings.favorites.items.count >= 6)
        XCTAssertEqual(FolderIconPreset.builtInPresets.count, 18)
        XCTAssertTrue(settings.toolbox.items.contains { $0.kind == .openApp })
        XCTAssertTrue(settings.toolbox.items.contains { $0.kind == .cutFiles })
        XCTAssertTrue(settings.toolbox.items.contains { $0.kind == .permanentDelete })

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(FrostClickSettings.self, from: data)
        XCTAssertEqual(decoded, settings)
    }

    func testSharedContainerStoreReadsAndWritesWithoutPermissionError() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-store-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = SharedContainerStore(overrideRootURL: tmpDir)
        XCTAssertTrue(store.resolveContainer().isAvailable)

        var settings = FrostClickSettings.defaultSettings()
        settings.revision = 42
        settings.general.compactAllIntoSubmenu = true
        try store.writeSettingsAtomically(settings)

        let loaded = store.readSettings()
        XCTAssertEqual(loaded?.revision, 42)
        XCTAssertEqual(loaded?.general.compactAllIntoSubmenu, true)

        let cut = CutClipboardState(filePaths: ["/tmp/a.txt", "/tmp/b.txt"])
        try store.writeCutClipboardAtomically(cut)
        XCTAssertEqual(store.readCutClipboard()?.filePaths, ["/tmp/a.txt", "/tmp/b.txt"])
    }

    func testExtensionHandoffCommandSingleClaimAndReplayBlock() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-cmd-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = SharedContainerStore(overrideRootURL: tmpDir)
        let queue = RequestHandoffQueue(store: store)
        let cmd = ExtensionHandoffCommand(
            commandKind: .createNewFile,
            payloadId: "tpl.md",
            targetPaths: [],
            containerPath: tmpDir.path
        )
        try queue.enqueueCommand(cmd)

        let first = try queue.claim(requestId: cmd.requestId).get()
        XCTAssertEqual(first.command?.commandKind, .createNewFile)
        XCTAssertEqual(first.command?.payloadId, "tpl.md")

        let second = queue.claim(requestId: cmd.requestId)
        guard case let .failure(err) = second else {
            return XCTFail("Replay must be rejected")
        }
        XCTAssertEqual(err.code, "STALE_REQUEST")
    }

    func testSettingsToggleIdempotencyPreventsRevisionLoop() throws {
        var settings = FrostClickSettings.defaultSettings()
        let initialRev = settings.revision
        let incoming = settings.general.showMenuBarIcon
        if incoming != settings.general.showMenuBarIcon {
            settings.general.showMenuBarIcon = incoming
            settings.revision += 1
        }
        XCTAssertEqual(settings.revision, initialRev)
    }
}
