import XCTest

final class FixtureParityTests: XCTestCase {
    private func fixturesDirectory() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // FrostClickTests
            .deletingLastPathComponent() // mac
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("fixtures", isDirectory: true)
    }

    func testAllFixturesMatchRustAndSwiftModels() throws {
        let dir = fixturesDirectory()
        let snapData = try Data(contentsOf: dir.appendingPathComponent("snapshot_default.json"))
        let snapshot = try JSONDecoder().decode(ConfigSnapshotDTO.self, from: snapData)

        let cases: [(String, String)] = [
            ("context_container_empty.json", "expected/menu_container_empty.json"),
            ("context_single_folder.json", "expected/menu_single_folder.json"),
            ("context_single_file.json", "expected/menu_single_file.json"),
            ("context_multi_mixed.json", "expected/menu_multi_mixed.json"),
            ("context_no_target.json", "expected/menu_no_target.json"),
        ]

        for (ctxName, expectedName) in cases {
            let ctxData = try Data(contentsOf: dir.appendingPathComponent(ctxName))
            let ctx = try JSONDecoder().decode(MenuContextDTO.self, from: ctxData)
            let expectedData = try Data(contentsOf: dir.appendingPathComponent(expectedName))
            let expected = try JSONDecoder().decode(MenuModelDTO.self, from: expectedData)

            let actual = try FrostClickFFIBridge.buildMenu(snapshot: snapshot, context: ctx).get()
            XCTAssertEqual(actual, expected, "Fixture parity failed for \(ctxName)")
        }

        let compactSnapData = try Data(contentsOf: dir.appendingPathComponent("snapshot_compact.json"))
        let compactSnap = try JSONDecoder().decode(ConfigSnapshotDTO.self, from: compactSnapData)
        let folderCtxData = try Data(contentsOf: dir.appendingPathComponent("context_single_folder.json"))
        let folderCtx = try JSONDecoder().decode(MenuContextDTO.self, from: folderCtxData)
        let expectedCompactData = try Data(contentsOf: dir.appendingPathComponent("expected/menu_compact_folder.json"))
        let expectedCompact = try JSONDecoder().decode(MenuModelDTO.self, from: expectedCompactData)
        let actualCompact = try FrostClickFFIBridge.buildMenu(snapshot: compactSnap, context: folderCtx).get()
        XCTAssertEqual(actualCompact, expectedCompact)

        let futureData = try Data(contentsOf: dir.appendingPathComponent("snapshot_future_version.json"))
        let emptyCtxData = try Data(contentsOf: dir.appendingPathComponent("context_container_empty.json"))
        let futureResult = FrostClickFFIBridge.buildMenu(snapshotData: futureData, contextData: emptyCtxData)
        guard case let .failure(err) = futureResult else {
            return XCTFail("Expected failure for snapshot_future_version.json")
        }
        XCTAssertEqual(err.code, "UNSUPPORTED_SCHEMA_VERSION")
    }
}
