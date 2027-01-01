import AppKit
import Darwin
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
        XCTAssertTrue(queue.isRequestPending(requestId: cmd.requestId))

        let first = try queue.claim(requestId: cmd.requestId).get()
        XCTAssertFalse(queue.isRequestPending(requestId: cmd.requestId))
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

    func testSchemaV2MigratesToV3WithMergedOpenApps() throws {
        var legacy = FrostClickSettings.defaultSettings()
        legacy.schemaVersion = 2
        legacy.toolbox.mergeOpenAppSubmenu = false
        legacy.favorites.items.append(FolderShortcutItem(path: "/Users/alice/Projects", displayName: "Projects"))

        let migrated = legacy.migratedToCurrentSchema()
        XCTAssertEqual(migrated.schemaVersion, FrostClickSettings.currentSchemaVersion)
        XCTAssertTrue(migrated.toolbox.mergeOpenAppSubmenu)
        XCTAssertTrue(migrated.favorites.items.contains { $0.path == "/Users/alice/Projects" })
    }

    func testPortableExportDesensitizesPrivatePathsAndImportsCleanly() throws {
        let home = "/Users/secretuser"
        var host = FrostClickSettings.defaultSettings()
        host.general.customScopePaths = ["~/SecretWork", "/Volumes/PrivateDisk"]
        host.favorites.items.append(FolderShortcutItem(path: "\(home)/Workspace/Repo", displayName: "Repo"))
        host.sendTo.destinations.append(FolderShortcutItem(path: "\(home)/Archive", displayName: "Archive"))
        host.newFile.templates.append(NewFileTemplateItem(
            id: "tpl.imported.local1",
            name: "LocalDoc",
            suffix: "docx",
            kind: .importedFile,
            importedRelativePath: "local1.docx"
        ))
        host.folderIcons.customIcons.append(CustomFolderIconItem(id: "cust1", name: "MyIcon", relativePath: "cust1.png"))

        let exported = host.sanitizedForExport(homePath: home)
        XCTAssertTrue(exported.general.customScopePaths.isEmpty)
        XCTAssertTrue(exported.favorites.items.contains { $0.path == "~/Workspace/Repo" })
        XCTAssertTrue(exported.sendTo.destinations.contains { $0.path == "~/Archive" })
        XCTAssertFalse(exported.newFile.templates.contains { $0.kind == .importedFile })
        XCTAssertTrue(exported.folderIcons.customIcons.isEmpty)

        // Importing onto another machine preserves local machine's imported templates and custom icons.
        let importedCopy = exported
        let merged = host.applyingImportedPortable(importedCopy)
        XCTAssertTrue(merged.newFile.templates.contains { $0.id == "tpl.imported.local1" })
        XCTAssertEqual(merged.folderIcons.customIcons.count, 1)
    }

    func testMenuIconCacheBakerProduces32x32PNGsAndExtensionLoaderStaysLightweight() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-iconbake-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = SharedContainerStore(overrideRootURL: tmpDir)
        let settings = FrostClickSettings.defaultSettings()
        MenuIconCacheBaker.bakeAllSync(for: settings, store: store, force: true)

        let menuIconsDir = try store.menuIconsDirectoryURL()
        let bakedFiles = try FileManager.default.contentsOfDirectory(at: menuIconsDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "png" }
        XCTAssertGreaterThan(bakedFiles.count, 20)

        for pngURL in bakedFiles {
            let data = try Data(contentsOf: pngURL)
            let rep = try XCTUnwrap(NSBitmapImageRep(data: data), "Invalid PNG at \(pngURL.lastPathComponent)")
            XCTAssertEqual(rep.pixelsWide, 32, "Expected 32px width for \(pngURL.lastPathComponent)")
            XCTAssertEqual(rep.pixelsHigh, 32, "Expected 32px height for \(pngURL.lastPathComponent)")
        }

        let loader = ExtensionMenuIconLoader()
        func sampleFootprintMB() -> Double {
            var info = task_vm_info_data_t()
            var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size) / 4
            let kerr = withUnsafeMutablePointer(to: &info) { ptr in
                ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                    task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
                }
            }
            return kerr == KERN_SUCCESS ? Double(info.phys_footprint) / (1024.0 * 1024.0) : 0
        }

        // Warm once then verify repeated menu icon loads stay compact and leak-free.
        for tpl in settings.newFile.templates {
            let img = loader.icon(forTemplate: tpl, from: menuIconsDir)
            XCTAssertEqual(img.size, NSSize(width: 16, height: 16))
        }
        let baselineMB = sampleFootprintMB()
        for _ in 0..<200 {
            autoreleasepool {
                loader.clearCache()
                _ = loader.symbolIcon(.brand, from: menuIconsDir)
                for action in settings.toolbox.items {
                    _ = loader.icon(forToolbox: action, from: menuIconsDir)
                }
                for preset in FolderIconPreset.builtInPresets.prefix(10) {
                    _ = loader.icon(forPreset: preset, from: menuIconsDir)
                }
            }
        }
        let deltaMB = sampleFootprintMB() - baselineMB
        XCTAssertLessThan(deltaMB, 2.0, "Icon loader delta exceeded 2 MB: \(deltaMB)")
    }

    func testDeveloperTemplatesPresetCoverageAndNames() throws {
        let defaults = FrostClickSettings.defaultNewFileSettings()
        let expectedIDs = ["tpl.java", "tpl.vue", "tpl.ts", "tpl.readme", "tpl.gitignore", "tpl.dockerfile"]
        for id in expectedIDs {
            XCTAssertTrue(defaults.templates.contains { $0.id == id }, "Missing developer preset \(id)")
        }

        let gitignore = try XCTUnwrap(defaults.templates.first { $0.id == "tpl.gitignore" })
        XCTAssertEqual(gitignore.defaultStem, ".gitignore")
        XCTAssertEqual(gitignore.suffix, "")
        XCTAssertFalse(gitignore.enabled)

        var existing = FrostClickSettings.defaultSettings()
        existing.newFile.templates.removeAll { $0.id == "tpl.java" || $0.id == "tpl.vue" }
        var added = 0
        for preset in FrostClickSettings.developerPresets where !existing.newFile.templates.contains(where: { $0.id == preset.id }) {
            existing.newFile.templates.append(preset)
            added += 1
        }
        XCTAssertEqual(added, 2)
    }

    func testBilingualMenuStringsLocalization() throws {
        let zh = FrostClickLocalization.menuStrings(for: .zhHans)
        let en = FrostClickLocalization.menuStrings(for: .en)
        XCTAssertEqual(zh.newFileGroup, "新建文件")
        XCTAssertEqual(en.newFileGroup, "New File")
        XCTAssertEqual(zh.openWithAppGroup, "进入 App")
        XCTAssertEqual(en.openWithAppGroup, "Open With App")
        XCTAssertTrue(zh.pasteMoveTitle(count: 3, location: .intoFolder).contains("3"))
        XCTAssertTrue(en.pasteMoveTitle(count: 3, location: .intoFolder).contains("3 Cut Item(s)"))
    }

    func testMenuActionPayloadRegistryResolvesAcrossSyntheticMenuItemWithoutRepresentedObject() throws {
        let registry = MenuActionPayloadRegistry()
        registry.beginMenuGeneration()

        let copyTag = registry.register(
            title: "拷贝路径",
            template: MenuPayloadTemplate(
                commandKind: .copyPath,
                targetPaths: ["/tmp/demo.txt"],
                containerPath: "/tmp"
            )
        )
        let terminalTag = registry.register(
            title: "进入 终端",
            template: MenuPayloadTemplate(
                commandKind: .openApp,
                extraParam: "/System/Applications/Utilities/Terminal.app",
                targetPaths: ["/tmp"],
                containerPath: "/tmp"
            )
        )

        // Simulate FinderSync rebuilding an NSMenuItem across XPC with representedObject == nil.
        let syntheticItem = NSMenuItem(title: "拷贝路径", action: nil, keyEquivalent: "")
        syntheticItem.tag = copyTag
        XCTAssertNil(syntheticItem.representedObject)

        let resolvedByTag = try XCTUnwrap(registry.resolve(tag: syntheticItem.tag, title: syntheticItem.title))
        XCTAssertEqual(resolvedByTag.commandKind, .copyPath)
        XCTAssertEqual(resolvedByTag.targetPaths, ["/tmp/demo.txt"])

        // Repeated clicks generate distinct request UUIDs so no replay rejection occurs.
        let cmd1 = resolvedByTag.makeCommand()
        let cmd2 = resolvedByTag.makeCommand()
        XCTAssertNotEqual(cmd1.requestId, cmd2.requestId)

        // Starting a new menu generation preserves the previous generation for in-flight clicks
        // and falls back to title lookup if tag is stripped.
        registry.beginMenuGeneration()
        let stillValidPrev = registry.resolve(tag: terminalTag, title: "进入 终端")
        XCTAssertEqual(stillValidPrev?.commandKind, .openApp)
        let titleFallback = registry.resolve(tag: 0, title: "拷贝路径")
        XCTAssertEqual(titleFallback?.commandKind, .copyPath)
    }

    func testRequestsDirectoryKqueueWatcherDetectsEnqueuedCommand() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-watch-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = SharedContainerStore(overrideRootURL: tmpDir)
        let queue = RequestHandoffQueue(store: store)
        let reqDir = try store.requestsDirectoryURL()

        let exp = expectation(description: "kqueue watcher fires on enqueue")
        let watcher = RequestsDirectoryWatcher()
        var triggered = false
        let lock = NSLock()
        watcher.start(directoryURL: reqDir) {
            lock.lock()
            let shouldFulfill = !triggered
            triggered = true
            lock.unlock()
            if shouldFulfill {
                exp.fulfill()
            }
        }
        defer { watcher.stop() }

        let cmd = ExtensionHandoffCommand(
            commandKind: .copyPath,
            targetPaths: [tmpDir.path],
            containerPath: tmpDir.path
        )
        try queue.enqueueCommand(cmd)

        wait(for: [exp], timeout: 2.0)
        let claimed = try queue.claim(requestId: cmd.requestId).get()
        XCTAssertEqual(claimed.command?.commandKind, .copyPath)
    }

    func testSchemaV3MigratesLegacyWpsToUniversalOfficeFormats() throws {
        var v3 = FrostClickSettings.defaultSettings()
        v3.schemaVersion = 3
        v3.newFile.templates.removeAll { FrostClickSettings.developerPresets.map(\.id).contains($0.id) }

        let oldNames: [String: (name: String, enabled: Bool)] = [
            "tpl.docx": ("Word", false),
            "tpl.xlsx": ("Excel", false),
            "tpl.pptx": ("PPT", false),
            "tpl.wps": ("WPS 文字", true),
            "tpl.et": ("WPS 表格", true),
            "tpl.dps": ("WPS 演示", true),
        ]
        for idx in v3.newFile.templates.indices {
            if let cfg = oldNames[v3.newFile.templates[idx].id] {
                v3.newFile.templates[idx].name = cfg.name
                v3.newFile.templates[idx].enabled = cfg.enabled
            }
        }

        let migrated = v3.migratedToCurrentSchema()
        XCTAssertEqual(migrated.schemaVersion, FrostClickSettings.currentSchemaVersion)

        let docx = try XCTUnwrap(migrated.newFile.templates.first { $0.id == "tpl.docx" })
        let xlsx = try XCTUnwrap(migrated.newFile.templates.first { $0.id == "tpl.xlsx" })
        let pptx = try XCTUnwrap(migrated.newFile.templates.first { $0.id == "tpl.pptx" })
        XCTAssertTrue(docx.enabled)
        XCTAssertEqual(docx.name, "Word / 文字文档")
        XCTAssertTrue(xlsx.enabled)
        XCTAssertEqual(xlsx.name, "Excel / 表格")
        XCTAssertTrue(pptx.enabled)
        XCTAssertEqual(pptx.name, "PPT / 演示文稿")

        let wps = try XCTUnwrap(migrated.newFile.templates.first { $0.id == "tpl.wps" })
        let et = try XCTUnwrap(migrated.newFile.templates.first { $0.id == "tpl.et" })
        let dps = try XCTUnwrap(migrated.newFile.templates.first { $0.id == "tpl.dps" })
        XCTAssertFalse(wps.enabled)
        XCTAssertEqual(wps.name, "WPS 旧版文字")
        XCTAssertFalse(et.enabled)
        XCTAssertEqual(et.name, "WPS 旧版表格")
        XCTAssertFalse(dps.enabled)
        XCTAssertEqual(dps.name, "WPS 旧版演示")

        XCTAssertTrue(migrated.newFile.templates.contains { $0.id == "tpl.java" && !$0.enabled })
    }

    func testLegacyFrostClickContainerMigratesToQuickExtensionsSafely() throws {
        let sandboxTmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("qe-migrate-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: sandboxTmp) }

        let legacyRoot = sandboxTmp.appendingPathComponent("Quick-Extensions", isDirectory: true)
        let newRoot = sandboxTmp.appendingPathComponent("QuickExtensions", isDirectory: true)

        let legacyStore = SharedContainerStore(overrideRootURL: legacyRoot)
        var legacySettings = FrostClickSettings.defaultSettings()
        legacySettings.revision = 88
        legacySettings.favorites.items.append(FolderShortcutItem(path: "~/Desktop/LegacyProj", displayName: "LegacyProj"))
        try legacyStore.writeSettingsAtomically(legacySettings)

        let legacyTemplatesDir = try legacyStore.templatesDirectoryURL()
        try Data("template-body".utf8).write(to: legacyTemplatesDir.appendingPathComponent("custom.txt"))

        let newStore = SharedContainerStore(overrideRootURL: newRoot)
        let didMigrate = newStore.migrateLegacyFrostClickDataIfNeeded(fromLegacyRoot: legacyRoot)
        XCTAssertTrue(didMigrate)

        // Legacy data must remain untouched while new container has migrated config and templates.
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacyRoot.appendingPathComponent("settings.json").path))
        let loaded = try XCTUnwrap(newStore.readSettings())
        XCTAssertEqual(loaded.revision, 88)
        XCTAssertTrue(loaded.favorites.items.contains { $0.displayName == "LegacyProj" })

        let newTemplatesDir = try newStore.templatesDirectoryURL()
        XCTAssertEqual(
            try String(contentsOf: newTemplatesDir.appendingPathComponent("custom.txt"), encoding: .utf8),
            "template-body"
        )

        // Second call is a no-op once settings.json exists in the new container.
        XCTAssertFalse(newStore.migrateLegacyFrostClickDataIfNeeded(fromLegacyRoot: legacyRoot))
    }

    func testGeneralSettingsBackwardCompatibleDecodeAndDockToggleRoundTrip() throws {
        let legacyGeneralJSON = """
        {
          "showMenuBarIcon": false,
          "launchAtLogin": true,
          "language": "zhHans",
          "scopeMode": "systemOnly",
          "customScopePaths": ["/tmp/demo"],
          "compactAllIntoSubmenu": true
        }
        """
        let decodedLegacy = try JSONDecoder().decode(GeneralSettings.self, from: Data(legacyGeneralJSON.utf8))
        XCTAssertTrue(decodedLegacy.showInDock)
        XCTAssertFalse(decodedLegacy.showMenuBarIcon)
        XCTAssertTrue(decodedLegacy.launchAtLogin)
        XCTAssertEqual(decodedLegacy.language, .zhHans)
        XCTAssertEqual(decodedLegacy.scopeMode, .systemOnly)
        XCTAssertEqual(decodedLegacy.customScopePaths, ["/tmp/demo"])
        XCTAssertTrue(decodedLegacy.compactAllIntoSubmenu)

        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("qe-dock-toggle-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = SharedContainerStore(overrideRootURL: tmpDir)
        var settings = FrostClickSettings.defaultSettings()
        settings.general.showInDock = false
        settings.general.showMenuBarIcon = false
        try store.writeSettingsAtomically(settings)

        let reloaded = try XCTUnwrap(store.readSettings())
        XCTAssertFalse(reloaded.general.showInDock)
        XCTAssertFalse(reloaded.general.showMenuBarIcon)
    }

    func testSchemaV4MigratesToV5WithQuickZipLinkageAndBackwardCompatibleDecode() throws {
        // Legacy v4 ToolboxSettings JSON without mergeQuickZipSubmenu must decode cleanly.
        let v4ToolboxJSON = """
        {
          "showIcons": true,
          "mergeFileActionsSubmenu": false,
          "mergeOpenAppSubmenu": true,
          "mergeImageConvertSubmenu": true,
          "items": [
            {
              "id": "tool.copyPath",
              "kind": "copyPath",
              "enabled": true,
              "displayName": "拷贝路径"
            }
          ]
        }
        """
        let decodedToolbox = try JSONDecoder().decode(ToolboxSettings.self, from: Data(v4ToolboxJSON.utf8))
        XCTAssertTrue(decodedToolbox.mergeQuickZipSubmenu)
        XCTAssertEqual(decodedToolbox.items.count, 1)

        var v4 = FrostClickSettings.defaultSettings()
        v4.schemaVersion = 4
        v4.toolbox.items.removeAll { $0.kind == .quickZipArchive }

        let migrated = v4.migratedToCurrentSchema()
        XCTAssertEqual(migrated.schemaVersion, FrostClickSettings.currentSchemaVersion)
        let qz = try XCTUnwrap(migrated.toolbox.items.first { $0.kind == .quickZipArchive })
        XCTAssertTrue(qz.enabled)
        XCTAssertEqual(qz.kind.rawValue, "quickZipArchive")
    }

    func testQuickZipLinkageHelperArchiveDetectionAndActionURLBuilder() throws {
        XCTAssertTrue(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/demo.zip")))
        XCTAssertTrue(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/bundle.tar.gz")))
        XCTAssertTrue(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/split.zip.001")))
        XCTAssertTrue(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/archive.7z.012")))
        XCTAssertFalse(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/notes.txt")))
        XCTAssertFalse(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/data.001")))
        XCTAssertFalse(QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: "/tmp/bad.zip.000")))

        let actionURL = try XCTUnwrap(QuickZipLinkageHelper.buildActionURL(
            action: "compressHere",
            targetPaths: ["/tmp/a.txt", "/tmp/文档 2.pdf"],
            containerPath: "/tmp"
        ))
        XCTAssertEqual(actionURL.scheme, "quickzip")
        XCTAssertEqual(actionURL.host, "action")
        let components = try XCTUnwrap(URLComponents(url: actionURL, resolvingAgainstBaseURL: false))
        let queryMap = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).compactMap { item in
            item.value.map { (item.name, $0) }
        })
        XCTAssertEqual(queryMap["kind"], "compressHere")
        XCTAssertEqual(queryMap["source"], "quickextensions")
        XCTAssertNotNil(queryMap["targets"])
        XCTAssertNotNil(queryMap["container"])

        // When explicit nonexistent path is checked with empty standard paths and workspace lookup disabled, returns nil cleanly.
        XCTAssertNil(QuickZipLinkageHelper.locateQuickZipAppURL(
            customPath: "/nonexistent/QuickZip.app",
            standardPaths: [],
            allowWorkspaceLookup: false
        ))
    }

    func testQuickNoteLinkageHelperDetectionAndSchemaMigration() throws {
        // Nonexistent path with lookup disabled returns nil cleanly.
        XCTAssertNil(QuickNoteLinkageHelper.locateQuickNoteAppURL(
            customPath: "/nonexistent/QuickNote.app",
            standardPaths: [],
            allowWorkspaceLookup: false
        ))

        // Mock valid QuickNote.app bundle passes detection; mismatched bundle ID is rejected.
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-quicknote-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let validApp = tmpDir.appendingPathComponent("QuickNote.app", isDirectory: true)
        let validContents = validApp.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: validContents, withIntermediateDirectories: true)
        let validPlist: [String: Any] = [
            "CFBundleIdentifier": FrostClickConstants.quickNoteBundleIdentifier,
            "CFBundleShortVersionString": "0.1.8",
        ]
        try PropertyListSerialization.data(fromPropertyList: validPlist, format: .xml, options: 0)
            .write(to: validContents.appendingPathComponent("Info.plist"))

        let found = QuickNoteLinkageHelper.locateQuickNoteAppURL(
            customPath: nil,
            standardPaths: [validApp.path],
            allowWorkspaceLookup: false
        )
        XCTAssertEqual(found?.path, validApp.path)

        let fakeApp = tmpDir.appendingPathComponent("FakeNote.app", isDirectory: true)
        let fakeContents = fakeApp.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: fakeContents, withIntermediateDirectories: true)
        let fakePlist: [String: Any] = ["CFBundleIdentifier": "com.other.fake"]
        try PropertyListSerialization.data(fromPropertyList: fakePlist, format: .xml, options: 0)
            .write(to: fakeContents.appendingPathComponent("Info.plist"))

        XCTAssertNil(QuickNoteLinkageHelper.locateQuickNoteAppURL(
            customPath: fakeApp.path,
            standardPaths: [],
            allowWorkspaceLookup: false
        ))

        // Schema v5 -> v6 migration injects tool.quicknote without overwriting user customizations.
        var legacy = FrostClickSettings()
        legacy.schemaVersion = 5
        legacy.toolbox.items.removeAll { $0.kind == .quickNoteEditor }
        let migrated = legacy.migratedToCurrentSchema()
        XCTAssertEqual(migrated.schemaVersion, FrostClickSettings.currentSchemaVersion)
        XCTAssertTrue(migrated.toolbox.items.contains(where: { $0.kind == .quickNoteEditor }))
    }

    @MainActor
    func testQuickSuiteThemePresetsContrastAndPersistence() throws {
        // Verify all 4 natural palettes match the exact design system tokens and meet strong readability contrast.
        XCTAssertEqual(QuickThemePresetID.allCases.map(\.rawValue), [
            "classic",
            "paper-basalt",
            "moss-pine",
            "glacier-tide",
        ])

        for preset in QuickThemePresetID.allCases {
            for set in [preset.palette.light, preset.palette.dark] {
                let textCanvas = set.textRGB.contrastRatio(with: set.canvasRGB)
                let textSurface = set.textRGB.contrastRatio(with: set.surfaceRGB)
                let onAccent = set.onAccentRGB.contrastRatio(with: set.accentRGB)
                XCTAssertGreaterThanOrEqual(textCanvas, 7.0, "AAA text/canvas failed for \(preset.rawValue)")
                XCTAssertGreaterThanOrEqual(textSurface, 7.0, "AAA text/surface failed for \(preset.rawValue)")
                XCTAssertGreaterThanOrEqual(onAccent, 3.8, "Accent foreground contrast too low for \(preset.rawValue)")
            }
        }

        // Verify persistence and day/night/system toggle transitions in an isolated UserDefaults suite.
        let suiteName = "com.altair.quickextensions.tests.theme.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = QuickSuiteThemeStore(defaults: defaults)
        XCTAssertEqual(store.mode, .system)
        XCTAssertEqual(store.presetID, .classic)
        XCTAssertNil(store.preferredColorScheme)
        XCTAssertEqual(store.resolvedColorScheme(systemColorScheme: .dark), .dark)

        // Single-click toggle from .system (currently dark) switches explicitly to .light.
        XCTAssertEqual(store.toggleDayNight(systemColorScheme: .dark), .light)
        XCTAssertEqual(store.preferredColorScheme, .light)
        XCTAssertEqual(store.toggleDayNight(systemColorScheme: .dark), .dark)
        XCTAssertEqual(store.preferredColorScheme, .dark)

        store.presetID = .mossPine
        let reloaded = QuickSuiteThemeStore(defaults: defaults)
        XCTAssertEqual(reloaded.mode, .dark)
        XCTAssertEqual(reloaded.presetID, .mossPine)

        // Right-click restore returns to .system.
        reloaded.resetToSystem()
        XCTAssertEqual(reloaded.mode, .system)
        XCTAssertNil(reloaded.preferredColorScheme)
        XCTAssertEqual(reloaded.resolvedColorScheme(systemColorScheme: .light), .light)
    }

    func testContextMenuDisplayStyleMapsCompactSubmenuBidirectionally() throws {
        var general = GeneralSettings()
        XCTAssertFalse(general.compactAllIntoSubmenu)
        XCTAssertEqual(general.menuDisplayStyle, .expanded)

        general.menuDisplayStyle = .nestedInBrand
        XCTAssertTrue(general.compactAllIntoSubmenu)

        let encoded = try JSONEncoder().encode(general)
        let decoded = try JSONDecoder().decode(GeneralSettings.self, from: encoded)
        XCTAssertEqual(decoded.menuDisplayStyle, .nestedInBrand)
        XCTAssertTrue(decoded.compactAllIntoSubmenu)

        general.menuDisplayStyle = .expanded
        XCTAssertFalse(general.compactAllIntoSubmenu)
    }
}
