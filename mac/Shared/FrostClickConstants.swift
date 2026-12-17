import Foundation

public enum FrostClickConstants {
    public static let hostBundleIdentifier = "com.songh.frostclick"
    public static let finderExtensionBundleIdentifier = "com.songh.frostclick.FinderSync"
    public static let defaultAppGroupIdentifier = "group.com.songh.frostclick"
    public static let urlScheme = "frostclick"
    public static let handoffHost = "handoff"

    public static let configUpdatedNotification = Notification.Name("com.songh.frostclick.configUpdated")
    public static let handoffRequestedNotification = Notification.Name("com.songh.frostclick.handoffRequested")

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
