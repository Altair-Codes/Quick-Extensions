import XCTest

final class FrostClickFFITests: XCTestCase {
    func testVersionAndABIVersion() throws {
        XCTAssertEqual(FrostClickFFIBridge.abiVersion, 1)
        let version = try FrostClickFFIBridge.version().get()
        XCTAssertEqual(version.abiVersion, 1)
        XCTAssertEqual(version.coreSchemaVersion, 1)
        XCTAssertFalse(version.crateVersion.isEmpty)
    }

    func testRoundTripEmptyChineseUnknownEnumAndFutureSchema() throws {
        // 1. Empty config & Chinese label
        let emptySnap = ConfigSnapshotDTO(
            schemaVersion: 1,
            revision: 1,
            locale: .zhHans,
            menuStyle: MenuStyleConfigDTO(compactSubmenu: false, maxPinned: 3),
            actions: [],
            templates: [],
            apps: [],
            favorites: []
        )
        let ctx = MenuContextDTO(source: .finderSync, targetKind: .containerEmpty)
        let menu = try FrostClickFFIBridge.buildMenu(snapshot: emptySnap, context: ctx).get()
        XCTAssertTrue(menu.items.isEmpty)

        // 2. Missing fields & unknown enum in JSON payload
        let sparseJSON = Data("""
        {
          "schemaVersion": 1,
          "revision": 7,
          "actions": [
            {"id":"future.item","kind":"futureBrandNewKind","enabled":true,"order":1},
            {"id":"new.note","kind":"createText","ref":"md","enabled":true,"order":2}
          ],
          "templates": [
            {"id":"md","stem":"中文笔记 🚀","suffix":"md"}
          ]
        }
        """.utf8)
        let decodedSnap = try JSONDecoder().decode(ConfigSnapshotDTO.self, from: sparseJSON)
        XCTAssertEqual(decodedSnap.actions[0].kind, .unknown("futureBrandNewKind"))
        let menu2 = try FrostClickFFIBridge.buildMenu(snapshotData: sparseJSON, contextData: JSONEncoder().encode(ctx)).get()
        XCTAssertEqual(menu2.items.count, 1)
        XCTAssertEqual(menu2.items[0].id, "group.newFile")

        // 3. Future schema version must return UNSUPPORTED_SCHEMA_VERSION
        let futureJSON = Data(#"{"schemaVersion": 99, "revision": 1}"#.utf8)
        let res = FrostClickFFIBridge.buildMenu(snapshotData: futureJSON, contextData: try JSONEncoder().encode(ctx))
        switch res {
        case .success:
            XCTFail("Expected UNSUPPORTED_SCHEMA_VERSION error")
        case let .failure(err):
            XCTAssertEqual(err.code, "UNSUPPORTED_SCHEMA_VERSION")
        }
    }

    func testValidateActionPlansAndStaleRejection() throws {
        let snap = ConfigSnapshotDTO(
            schemaVersion: 1,
            revision: 12,
            locale: .zhHans,
            menuStyle: MenuStyleConfigDTO(),
            actions: [
                ActionItemDTO(id: "new.md", kind: .createText, refId: "md", enabled: true, pinned: false, order: 10),
                ActionItemDTO(id: "open.idea", kind: .openApp, refId: "idea", enabled: true, pinned: true, order: 20),
            ],
            templates: [
                TemplateDefDTO(id: "md", label: "Markdown", stem: "未命名", suffix: "md")
            ],
            apps: [
                AppDefDTO(id: "idea", label: "IDEA", accepts: [.folder], multi: false, available: true)
            ],
            favorites: [
                FavoriteDefDTO(id: "fav.demo", label: "demo", available: true, status: .ready)
            ]
        )

        let folderCtx = MenuContextDTO(source: .finderSync, targetKind: .singleFolder, selectionCount: 1, itemKinds: [.folder])

        let reqCreate = ActionRequestDTO(
            requestId: UUID().uuidString,
            expectedRevision: 12,
            actionId: "new.md",
            context: folderCtx,
            issuedAtEpochMs: 1_000,
            nowEpochMs: 2_000
        )
        let planCreate = try FrostClickFFIBridge.validateAction(request: reqCreate, latest: snap).get()
        guard case let .createText(actionId: createId, template: tpl) = planCreate else {
            return XCTFail("Expected createText plan")
        }
        XCTAssertEqual(createId, "new.md")
        XCTAssertEqual(tpl.stem, "未命名")

        let reqApp = ActionRequestDTO(
            requestId: UUID().uuidString,
            expectedRevision: 12,
            actionId: "open.idea",
            context: folderCtx,
            issuedAtEpochMs: 1_000,
            nowEpochMs: 2_000
        )
        let planApp = try FrostClickFFIBridge.validateAction(request: reqApp, latest: snap).get()
        guard case let .openApp(actionId: appActId, appId: appId, label: _, multi: multi) = planApp else {
            return XCTFail("Expected openApp plan")
        }
        XCTAssertEqual(appActId, "open.idea")
        XCTAssertEqual(appId, "idea")
        XCTAssertFalse(multi)

        let reqFav = ActionRequestDTO(
            requestId: UUID().uuidString,
            expectedRevision: 12,
            actionId: "open.favorite.fav.demo",
            context: folderCtx,
            issuedAtEpochMs: 1_000,
            nowEpochMs: 2_000
        )
        let planFav = try FrostClickFFIBridge.validateAction(request: reqFav, latest: snap).get()
        guard case let .openFolder(actionId: favActId, favoriteId: favId, label: favLabel) = planFav else {
            return XCTFail("Expected openFolder plan")
        }
        XCTAssertEqual(favActId, "open.favorite.fav.demo")
        XCTAssertEqual(favId, "fav.demo")
        XCTAssertEqual(favLabel, "demo")

        let expiredReq = ActionRequestDTO(
            requestId: UUID().uuidString,
            expectedRevision: 12,
            actionId: "new.md",
            context: folderCtx,
            issuedAtEpochMs: 1_000,
            nowEpochMs: 40_000
        )
        let expiredRes = FrostClickFFIBridge.validateAction(request: expiredReq, latest: snap)
        guard case let .failure(staleErr) = expiredRes else {
            return XCTFail("Expected STALE_REQUEST")
        }
        XCTAssertEqual(staleErr.code, "STALE_REQUEST")
    }
}
