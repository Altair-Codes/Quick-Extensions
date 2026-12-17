import Darwin
import XCTest

final class HandoffAndCreateTextTests: XCTestCase {
    func testAtomicHandoffSingleClaimAndExpirationSweep() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let store = SharedContainerStore(overrideRootURL: tempRoot)
        let queue = RequestHandoffQueue(store: store)

        let reqId = UUID().uuidString
        let now = Date()
        let nowMs = UInt64(now.timeIntervalSince1970 * 1000)
        let req = ActionRequestDTO(
            requestId: reqId,
            expectedRevision: 1,
            actionId: "copy.path",
            context: MenuContextDTO(source: .finderSync, targetKind: .containerEmpty),
            issuedAtEpochMs: nowMs,
            nowEpochMs: nowMs
        )
        let env = HandoffEnvelope(request: req, targetURLStrings: [], containerURLString: nil)
        try queue.enqueue(env)

        // First claim succeeds
        let firstClaim = queue.claim(requestId: reqId, now: now)
        XCTAssertEqual(try firstClaim.get(), env)

        // Second claim (replay) fails with STALE_REQUEST
        let secondClaim = queue.claim(requestId: reqId, now: now)
        guard case let .failure(replayErr) = secondClaim else {
            return XCTFail("Replay must be rejected")
        }
        XCTAssertEqual(replayErr.code, "STALE_REQUEST")

        // Expired request (> 30s) is rejected and swept
        let expiredId = UUID().uuidString
        let oldMs = nowMs - 45_000
        let oldReq = ActionRequestDTO(
            requestId: expiredId,
            expectedRevision: 1,
            actionId: "new.md",
            context: MenuContextDTO(source: .finderSync, targetKind: .containerEmpty),
            issuedAtEpochMs: oldMs,
            nowEpochMs: oldMs
        )
        try queue.enqueue(HandoffEnvelope(request: oldReq, targetURLStrings: [], containerURLString: nil))
        let removed = queue.sweepExpiredRequests(now: now)
        XCTAssertEqual(removed, 1)
        XCTAssertTrue(queue.pendingRequestIDs().isEmpty)
    }

    func testCreateTextAtFDPreservesExistingAndBorrowsFD() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-fd-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fd = Darwin.open(tempDir.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        XCTAssertGreaterThanOrEqual(fd, 0)
        defer { Darwin.close(fd) }

        let tpl = TemplateDefDTO(id: "md", label: "Markdown", stem: "未命名", suffix: "md", body: "# FrostClick\n")
        let first = try FrostClickFFIBridge.createTextAtFD(dirFD: fd, template: tpl).get()
        let second = try FrostClickFFIBridge.createTextAtFD(dirFD: fd, template: tpl).get()

        XCTAssertEqual(first.filename, "未命名.md")
        XCTAssertEqual(second.filename, "未命名 2.md")
        XCTAssertEqual(
            try String(contentsOf: tempDir.appendingPathComponent("未命名.md"), encoding: .utf8),
            "# FrostClick\n"
        )
        // Verify fd is still open (fcntl F_GETFD != -1)
        XCTAssertNotEqual(Darwin.fcntl(fd, F_GETFD), -1)
    }
}
