import Foundation

public enum FrostClickConstants {
    public static let hostBundleIdentifier = "com.songh.quickextensions"
    public static let finderExtensionBundleIdentifier = "com.songh.quickextensions.FinderSync"
    public static let defaultAppGroupIdentifier = "group.com.songh.quickextensions"
    public static let urlScheme = "quickextensions"
    public static let handoffHost = "handoff"

    public static let configUpdatedNotification = Notification.Name("com.songh.quickextensions.configUpdated")
    public static let handoffRequestedNotification = Notification.Name("com.songh.quickextensions.handoffRequested")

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
