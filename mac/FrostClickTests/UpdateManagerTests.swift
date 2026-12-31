import XCTest

final class UpdateManagerTests: XCTestCase {
    func testSemanticVersionParsingAndMonotonicComparison() {
        XCTAssertEqual(SemanticVersion(rawString: "v0.2.0"), SemanticVersion(major: 0, minor: 2, patch: 0))
        XCTAssertEqual(SemanticVersion(rawString: "1.2"), SemanticVersion(major: 1, minor: 2, patch: 0))
        XCTAssertNil(SemanticVersion(rawString: "invalid"))
        XCTAssertNil(SemanticVersion(rawString: "1.2.3.4"))

        XCTAssertTrue(SemanticVersion.isNewer(
            candidateVersion: "0.2.0",
            candidateBuild: 1,
            thanCurrentVersion: "0.1.0",
            currentBuild: 5
        ))
        XCTAssertTrue(SemanticVersion.isNewer(
            candidateVersion: "0.1.0",
            candidateBuild: 2,
            thanCurrentVersion: "0.1.0",
            currentBuild: 1
        ))
        XCTAssertFalse(SemanticVersion.isNewer(
            candidateVersion: "0.1.0",
            candidateBuild: 1,
            thanCurrentVersion: "0.1.0",
            currentBuild: 1
        ))
        XCTAssertFalse(SemanticVersion.isNewer(
            candidateVersion: "0.0.9",
            candidateBuild: 99,
            thanCurrentVersion: "0.1.0",
            currentBuild: 1
        ))
    }

    func testManifestDecodingAssetSelectionAndURLWhitelist() throws {
        let json = Data("""
        {
          "schemaVersion": 1,
          "appName": "QuickExtensions",
          "bundleIdentifier": "com.altair.quickextensions",
          "version": "0.6.7",
          "build": 16,
          "tag": "v0.6.7",
          "publishedAt": "2026-12-31T08:00:00Z",
          "minimumMacOS": "14.0",
          "releaseNotes": "新增特性",
          "releaseUrl": "https://github.com/Altair-Codes/Quick-Extensions/releases/tag/v0.6.7",
          "assets": {
            "universal": {
              "zipUrl": "https://github.com/Altair-Codes/Quick-Extensions/releases/download/v0.6.7/QuickExtensions-0.6.7-universal.zip",
              "dmgUrl": "https://github.com/Altair-Codes/Quick-Extensions/releases/download/v0.6.7/QuickExtensions-0.6.7-universal.dmg",
              "sha256": "fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210",
              "sizeBytes": 234567
            }
          }
        }
        """.utf8)

        let manifest = try JSONDecoder().decode(UpdateManifestDTO.self, from: json)
        XCTAssertEqual(manifest.selectAsset(forArchitecture: "arm64")?.sizeBytes, 234567)
        XCTAssertEqual(manifest.selectAsset(forArchitecture: "x86_64")?.sizeBytes, 234567)

        XCTAssertTrue(UpdateSecurityValidator.validateDownloadURL(
            URL(string: manifest.assets["universal"]!.zipUrl)!
        ))
        XCTAssertTrue(UpdateSecurityValidator.validateDownloadURL(
            URL(string: manifest.assets["universal"]!.dmgUrl!)!
        ))
        XCTAssertFalse(UpdateSecurityValidator.validateDownloadURL(
            URL(string: "http://github.com/Altair-Codes/Quick-Extensions/releases/download/v0.6.7/a.zip")!
        ))
        XCTAssertFalse(UpdateSecurityValidator.validateDownloadURL(
            URL(string: "https://evil-mirror.example.com/a.zip")!
        ))
    }

    func testSHA256ChecksumVerificationAndMinimumMacOS() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("frostclick-sha-test-\(UUID().uuidString).bin")
        try Data("FrostClick-Release-Payload".utf8).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let digest = try UpdateSecurityValidator.sha256Hex(ofFileAt: tmp)
        XCTAssertEqual(digest.count, 64)
        XCTAssertTrue(try UpdateSecurityValidator.verifyChecksum(fileURL: tmp, expectedSHA256: digest.uppercased()))

        // Tamper 1 byte -> verification must fail
        let tamperedDigest = (digest.hasPrefix("a") ? "b" : "a") + String(digest.dropFirst())
        XCTAssertFalse(try UpdateSecurityValidator.verifyChecksum(fileURL: tmp, expectedSHA256: tamperedDigest))

        XCTAssertTrue(UpdateSecurityValidator.satisfiesMinimumMacOS(
            "14.0",
            current: OperatingSystemVersion(majorVersion: 14, minorVersion: 5, patchVersion: 0)
        ))
        XCTAssertFalse(UpdateSecurityValidator.satisfiesMinimumMacOS(
            "15.0",
            current: OperatingSystemVersion(majorVersion: 14, minorVersion: 7, patchVersion: 0)
        ))
    }
}
