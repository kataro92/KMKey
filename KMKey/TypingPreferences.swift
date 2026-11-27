import Foundation
import KMKeyEngine

/// User-facing Telex options stored in UserDefaults.
enum TypingPreferences {
    private static let modernToneKey = "KMKey.modernToneStyle"
    private static let restoreKey = "KMKey.restoreNonVietnamese"
    private static let bareWKey = "KMKey.bareWAsU"

    static var options: TelexOptions {
        let defaults = UserDefaults.standard
        return TelexOptions(
            modernToneStyle: defaults.bool(forKey: modernToneKey),
            restoreNonVietnamese: defaults.object(forKey: restoreKey) as? Bool ?? true,
            bareWAsU: defaults.object(forKey: bareWKey) as? Bool ?? true
        )
    }

    static func update(_ change: (inout TelexOptions) -> Void) {
        var value = options
        change(&value)
        let defaults = UserDefaults.standard
        defaults.set(value.modernToneStyle, forKey: modernToneKey)
        defaults.set(value.restoreNonVietnamese, forKey: restoreKey)
        defaults.set(value.bareWAsU, forKey: bareWKey)
        NotificationCenter.default.post(name: .kmKeyTypingOptionsDidChange, object: nil)
    }
}
