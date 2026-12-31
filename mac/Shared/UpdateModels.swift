import CryptoKit
import Foundation

public enum UpdateConstants {
    public static let repositoryOwner = "Altair-Codes"
    public static let repositoryName = "Quick-Extensions"
    public static let defaultManifestURL = URL(
        string: "https://github.com/Altair-Codes/Quick-Extensions/releases/latest/download/update-manifest.json"
    )!
    public static let defaultReleasesURL = URL(
        string: "https://github.com/Altair-Codes/Quick-Extensions/releases"
    )!
    public static let allowedHTTPSHosts: Set<String> = [
        "github.com",
        "objects.githubusercontent.com",
        "release-assets.githubusercontent.com",
        "codeload.github.com",
    ]
    public static let supportedSchemaVersion: UInt32 = 1
}

public struct SemanticVersion: Comparable, Equatable, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init?(rawString: String) {
        var trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        if let dashIndex = trimmed.firstIndex(of: "-") {
            trimmed = String(trimmed[..<dashIndex])
        }
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.count <= 3 else {
            return nil
        }
        var nums: [Int] = []
        for part in parts {
            guard let value = Int(part), value >= 0 else {
                return nil
            }
            nums.append(value)
        }
        self.major = nums[0]
        self.minor = nums.count > 1 ? nums[1] : 0
        self.patch = nums.count > 2 ? nums[2] : 0
    }

    public init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    /// Monotonic comparison: newer semver wins; if semver matches, strictly higher build wins.
    public static func isNewer(
        candidateVersion: String,
        candidateBuild: Int,
        thanCurrentVersion currentVersion: String,
        currentBuild: Int
    ) -> Bool {
        guard let candidate = SemanticVersion(rawString: candidateVersion),
              let current = SemanticVersion(rawString: currentVersion) else {
            return false
        }
        if candidate > current {
            return true
        }
        if candidate == current {
            return candidateBuild > currentBuild
        }
        return false
    }
}

public struct UpdateAssetDTO: Codable, Equatable, Sendable {
    public let zipUrl: String
    public let dmgUrl: String?
    public let sha256: String
    public let sizeBytes: UInt64
    public let ed25519Signature: String?

    public init(
        zipUrl: String,
        dmgUrl: String? = nil,
        sha256: String,
        sizeBytes: UInt64,
        ed25519Signature: String? = nil
    ) {
        self.zipUrl = zipUrl
        self.dmgUrl = dmgUrl
        self.sha256 = sha256
        self.sizeBytes = sizeBytes
        self.ed25519Signature = ed25519Signature
    }
}

public struct UpdateManifestDTO: Codable, Equatable, Sendable {
    public let schemaVersion: UInt32
    public let appName: String
    public let bundleIdentifier: String
    public let version: String
    public let build: Int
    public let tag: String
    public let publishedAt: String
    public let minimumMacOS: String
    public let releaseNotes: String
    public let releaseUrl: String
    public let assets: [String: UpdateAssetDTO]

    public init(
        schemaVersion: UInt32,
        appName: String,
        bundleIdentifier: String,
        version: String,
        build: Int,
        tag: String,
        publishedAt: String,
        minimumMacOS: String,
        releaseNotes: String,
        releaseUrl: String,
        assets: [String: UpdateAssetDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.version = version
        self.build = build
        self.tag = tag
        self.publishedAt = publishedAt
        self.minimumMacOS = minimumMacOS
        self.releaseNotes = releaseNotes
        self.releaseUrl = releaseUrl
        self.assets = assets
    }

    public func selectAsset(forArchitecture arch: String) -> UpdateAssetDTO? {
        if let universal = assets["universal"] {
            return universal
        }
        return assets[arch]
    }
}

public enum UpdateSecurityValidator {
    public static func currentArchitecture() -> String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #else
        return "unknown"
        #endif
    }

    public static func validateDownloadURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https",
              let host = url.host?.lowercased(), !host.isEmpty else {
            return false
        }
        return UpdateConstants.allowedHTTPSHosts.contains { allowed in
            host == allowed || host.hasSuffix(".\(allowed)")
        }
    }

    public static func sha256Hex(ofFileAt url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        let chunkSize = 64 * 1024
        while true {
            let chunk = try handle.read(upToCount: chunkSize)
            if let chunk, !chunk.isEmpty {
                hasher.update(data: chunk)
            } else {
                break
            }
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func verifyChecksum(fileURL: URL, expectedSHA256: String) throws -> Bool {
        let normalizedExpected = expectedSHA256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard normalizedExpected.count == 64,
              normalizedExpected.allSatisfy({ $0.isHexDigit }) else {
            return false
        }
        let actual = try sha256Hex(ofFileAt: fileURL)
        return constantTimeEquals(actual, normalizedExpected)
    }

    public static func satisfiesMinimumMacOS(
        _ minimumVersion: String,
        current: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> Bool {
        guard let minVer = SemanticVersion(rawString: minimumVersion) else {
            return false
        }
        let curVer = SemanticVersion(
            major: current.majorVersion,
            minor: current.minorVersion,
            patch: current.patchVersion
        )
        return curVer >= minVer
    }

    private static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let lhs = Array(a.utf8)
        let rhs = Array(b.utf8)
        guard lhs.count == rhs.count else { return false }
        var diff: UInt8 = 0
        for i in lhs.indices {
            diff |= lhs[i] ^ rhs[i]
        }
        return diff == 0
    }
}
