import Foundation

public enum FrostClickLocalization {
    public static func brandName(for preference: LocalePreference = .zhHans) -> String {
        switch preference {
        case .en:
            return "FrostClick"
        case .zhHans, .unknown:
            return "霜键"
        }
    }

    public static func currentSystemPreference() -> LocalePreference {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "zh-hans"
        return preferred.hasPrefix("en") ? .en : .zhHans
    }

    public static func localizedMessage(for error: FrostClickErrorDTO, preference: LocalePreference = currentSystemPreference()) -> String {
        let base = preference == .en ? error.messageEn : error.messageZh
        let recovery = preference == .en ? error.recoveryEn : error.recoveryZh
        if recovery.isEmpty {
            return base
        }
        return "\(base) \(recovery)"
    }
}
