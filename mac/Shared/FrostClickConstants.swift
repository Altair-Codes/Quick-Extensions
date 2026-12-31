import AppKit
import Darwin
import Foundation

public enum FrostClickConstants {
    public static let hostBundleIdentifier = "com.altair.quickextensions"
    public static let finderExtensionBundleIdentifier = "com.altair.quickextensions.findersync"
    public static let defaultAppGroupIdentifier = "group.com.altair.quickextensions"
    public static let urlScheme = "quickextensions"
    public static let handoffHost = "handoff"

    public static let quickZipBundleIdentifier = "com.altair.quickzip"
    public static let quickZipURLScheme = "quickzip"
    public static let quickZipHandoffHost = "handoff"
    public static let quickZipActionHost = "action"
    public static let quickZipReleasesURL = "https://github.com/Altair-Codes/Quick-Zip/releases"
    public static let quickZipHandoffRequestedNotification = Notification.Name("com.altair.quickzip.handoffRequested")

    public static let quickNoteBundleIdentifier = "com.altair.quicknote"
    public static let quickNoteReleasesURL = "https://github.com/Altair-Codes/Quick-Note/releases"

    public static let configUpdatedNotification = Notification.Name("com.altair.quickextensions.configUpdated")
    public static let handoffRequestedNotification = Notification.Name("com.altair.quickextensions.handoffRequested")

    public static let requestMaxAgeSeconds: TimeInterval = 30.0
    public static let requestMaxAgeMs: UInt64 = 30_000
    public static let maxTelemetryEvents = 80

    public static func resolvedAppGroupIdentifier(bundle: Bundle = .main) -> String {
        if let val = bundle.object(forInfoDictionaryKey: "FrostClickAppGroupIdentifier") as? String,
           !val.isEmpty,
           !val.contains("$(") {
            return val
        }
        return defaultAppGroupIdentifier
    }
}

/// Shared QuickZip (`com.altair.quickzip`) detection, archive matching, and cross-app handoff helper.
/// Safe to call from both the host app and the sandboxed Finder Sync extension.
public enum QuickZipLinkageHelper {
    public static let archiveSingleExtensions: Set<String> = [
        "zip", "7z", "rar", "tar", "tgz", "txz", "tbz2", "tbz", "gz", "xz", "bz2",
    ]
    public static let compoundArchiveSuffixes: [String] = [
        ".tar.gz", ".tar.xz", ".tar.bz2",
    ]

    /// Returns `true` if the path looks like a supported archive or `.001`..`.999` split volume.
    public static func isArchiveURL(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return false
        }
        let lower = url.lastPathComponent.lowercased()
        if compoundArchiveSuffixes.contains(where: { lower.hasSuffix($0) && lower.count > $0.count }) {
            return true
        }
        if lower.count > 4 {
            let suffixStart = lower.index(lower.endIndex, offsetBy: -4)
            let tail = lower[suffixStart...]
            if tail.first == "." {
                let digits = tail.dropFirst()
                if digits.count == 3, digits.allSatisfy({ $0.isASCII && $0.isNumber }), digits != "000" {
                    let inner = String(lower[..<suffixStart])
                    if compoundArchiveSuffixes.contains(where: { inner.hasSuffix($0) && inner.count > $0.count }) {
                        return true
                    }
                    let innerExt = URL(fileURLWithPath: inner).pathExtension.lowercased()
                    if !innerExt.isEmpty && archiveSingleExtensions.contains(innerExt) {
                        return true
                    }
                }
            }
        }
        let ext = url.pathExtension.lowercased()
        return !ext.isEmpty && archiveSingleExtensions.contains(ext)
    }

    /// Detects whether QuickZip (`com.altair.quickzip`) is installed on this Mac.
    public static func locateQuickZipAppURL(
        customPath: String? = nil,
        standardPaths: [String]? = nil,
        allowWorkspaceLookup: Bool = true
    ) -> URL? {
        let fm = FileManager.default
        if let customPath, !customPath.isEmpty, fm.fileExists(atPath: customPath) {
            return URL(fileURLWithPath: customPath, isDirectory: true)
        }

        let candidates = standardPaths ?? [
            "/Applications/QuickZip.app",
            SharedContainerStore.realUserHomeURL().appendingPathComponent("Applications/QuickZip.app").path,
        ]
        for path in candidates where fm.fileExists(atPath: path) {
            return URL(fileURLWithPath: path, isDirectory: true)
        }

        if allowWorkspaceLookup,
           let wsURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: FrostClickConstants.quickZipBundleIdentifier),
           !wsURL.path.contains("/.Trash/"),
           fm.fileExists(atPath: wsURL.path) {
            return wsURL
        }
        return nil
    }

    public static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Builds a direct `quickzip://action?...` cross-app invocation URL.
    public static func buildActionURL(
        action: String,
        targetPaths: [String],
        containerPath: String?
    ) -> URL? {
        var components = URLComponents()
        components.scheme = FrostClickConstants.quickZipURLScheme
        components.host = FrostClickConstants.quickZipActionHost

        var items: [URLQueryItem] = [
            URLQueryItem(name: "kind", value: action),
            URLQueryItem(name: "source", value: "quickextensions"),
        ]
        if let targetsData = try? JSONEncoder().encode(targetPaths) {
            items.append(URLQueryItem(name: "targets", value: base64URLEncode(targetsData)))
        }
        if let containerPath, !containerPath.isEmpty, let containerData = containerPath.data(using: .utf8) {
            items.append(URLQueryItem(name: "container", value: base64URLEncode(containerData)))
        }
        components.queryItems = items
        return components.url
    }

    /// Writes a large-selection handoff command into QuickZip's shared requests queue and returns `quickzip://handoff?id=...`.
    public static func enqueueFileHandoffToQuickZip(
        action: String,
        targetPaths: [String],
        containerPath: String?
    ) throws -> URL {
        struct QuickZipHandoffPayload: Codable {
            let requestId: String
            let issuedAtEpochMs: UInt64
            let maxAgeMs: UInt64
            let action: String
            let targetPaths: [String]
            let containerPath: String?
            let source: String
        }

        let requestId = UUID().uuidString
        let payload = QuickZipHandoffPayload(
            requestId: requestId,
            issuedAtEpochMs: UInt64(Date().timeIntervalSince1970 * 1000),
            maxAgeMs: FrostClickConstants.requestMaxAgeMs,
            action: action,
            targetPaths: targetPaths,
            containerPath: containerPath,
            source: "quickextensions"
        )

        let reqDir = SharedContainerStore.realUserHomeURL()
            .appendingPathComponent("Library/Application Support/QuickZip/requests", isDirectory: true)
        try FileManager.default.createDirectory(at: reqDir, withIntermediateDirectories: true)

        let finalURL = reqDir.appendingPathComponent("\(requestId).json")
        let tmpURL = reqDir.appendingPathComponent(".\(requestId).tmp-\(UUID().uuidString)")
        let data = try JSONEncoder().encode(payload)
        try data.write(to: tmpURL)
        if Darwin.rename(tmpURL.path, finalURL.path) != 0 {
            let code = errno
            try? FileManager.default.removeItem(at: tmpURL)
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
        }

        DistributedNotificationCenter.default().postNotificationName(
            FrostClickConstants.quickZipHandoffRequestedNotification,
            object: requestId,
            userInfo: nil,
            deliverImmediately: true
        )

        var components = URLComponents()
        components.scheme = FrostClickConstants.quickZipURLScheme
        components.host = FrostClickConstants.quickZipHandoffHost
        components.queryItems = [URLQueryItem(name: "id", value: requestId)]
        return components.url ?? URL(string: "quickzip://handoff?id=\(requestId)")!
    }
}

/// Shared QuickNote (`com.altair.quicknote`) presence detection helper.
/// Safe to call from both the host app and the sandboxed Finder Sync extension.
public enum QuickNoteLinkageHelper {
    /// Detects whether QuickNote (`com.altair.quicknote`) is installed on this Mac.
    public static func locateQuickNoteAppURL(
        customPath: String? = nil,
        standardPaths: [String]? = nil,
        allowWorkspaceLookup: Bool = true
    ) -> URL? {
        let fm = FileManager.default
        if let customPath, !customPath.isEmpty, fm.fileExists(atPath: customPath) {
            let candidate = URL(fileURLWithPath: customPath, isDirectory: true)
            if verifyBundleIdentifier(candidate) {
                return candidate
            }
        }

        let candidates = standardPaths ?? [
            "/Applications/QuickNote.app",
            SharedContainerStore.realUserHomeURL().appendingPathComponent("Applications/QuickNote.app").path,
        ]
        for path in candidates where fm.fileExists(atPath: path) {
            let candidate = URL(fileURLWithPath: path, isDirectory: true)
            if verifyBundleIdentifier(candidate) {
                return candidate
            }
        }

        if allowWorkspaceLookup,
           let wsURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: FrostClickConstants.quickNoteBundleIdentifier),
           !wsURL.path.contains("/.Trash/"),
           fm.fileExists(atPath: wsURL.path),
           verifyBundleIdentifier(wsURL) {
            return wsURL
        }
        return nil
    }

    private static func verifyBundleIdentifier(_ appURL: URL) -> Bool {
        guard let bundle = Bundle(url: appURL),
              let bid = bundle.bundleIdentifier else {
            return false
        }
        return bid == FrostClickConstants.quickNoteBundleIdentifier
    }
}
