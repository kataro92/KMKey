import Foundation

public enum TelexTone: Character, CaseIterable, Sendable {
    case sac = "s"
    case huyen = "f"
    case hoi = "r"
    case nga = "x"
    case nang = "j"

    public init?(key: Character) {
        switch key.lowercased().first {
        case "s": self = .sac
        case "f": self = .huyen
        case "r": self = .hoi
        case "x": self = .nga
        case "j": self = .nang
        default: return nil
        }
    }

    var tableIndex: Int {
        switch self {
        case .sac: 0
        case .huyen: 1
        case .hoi: 2
        case .nga: 3
        case .nang: 4
        }
    }
}

/// Character-level helpers for Vietnamese letters (lowercase tables, case preserved by callers).
public enum TelexRules {
    public static let baseToneTable: [Character: [Character]] = [
        "a": ["á", "à", "ả", "ã", "ạ"],
        "ă": ["ắ", "ằ", "ẳ", "ẵ", "ặ"],
        "â": ["ấ", "ầ", "ẩ", "ẫ", "ậ"],
        "e": ["é", "è", "ẻ", "ẽ", "ẹ"],
        "ê": ["ế", "ề", "ể", "ễ", "ệ"],
        "i": ["í", "ì", "ỉ", "ĩ", "ị"],
        "o": ["ó", "ò", "ỏ", "õ", "ọ"],
        "ô": ["ố", "ồ", "ổ", "ỗ", "ộ"],
        "ơ": ["ớ", "ờ", "ở", "ỡ", "ợ"],
        "u": ["ú", "ù", "ủ", "ũ", "ụ"],
        "ư": ["ứ", "ừ", "ử", "ữ", "ự"],
        "y": ["ý", "ỳ", "ỷ", "ỹ", "ỵ"],
    ]

    /// Toned lowercase vowel → (toneless vowel, tone).
    public static let toneLookup: [Character: (base: Character, tone: TelexTone)] = {
        var map: [Character: (Character, TelexTone)] = [:]
        for (base, toned) in baseToneTable {
            for tone in TelexTone.allCases {
                map[toned[tone.tableIndex]] = (base, tone)
            }
        }
        return map
    }()

    public static let strippedToneTable: [Character: Character] = toneLookup.mapValues(\.base)

    /// Vowel mark → plain letter (lowercase).
    static let markStripTable: [Character: Character] = [
        "ă": "a", "â": "a", "ê": "e", "ô": "o", "ơ": "o", "ư": "u", "đ": "d",
    ]

    static func lower(_ c: Character) -> Character {
        Character(c.lowercased())
    }

    /// Applies `c`'s case to `replacement`.
    static func matchCase(_ replacement: Character, like c: Character) -> Character {
        c.isUppercase ? Character(replacement.uppercased()) : replacement
    }

    /// Lowercase, no tone (keeps â/ơ/… marks).
    static func toneless(_ c: Character) -> Character {
        let l = lower(c)
        return strippedToneTable[l] ?? l
    }

    /// Lowercase, no tone, no vowel marks: `Ấ` → `a`.
    static func plain(_ c: Character) -> Character {
        let t = toneless(c)
        return markStripTable[t] ?? t
    }

    static func isVowel(_ c: Character) -> Bool {
        switch plain(c) {
        case "a", "e", "i", "o", "u", "y": true
        default: false
        }
    }

    static func toneOf(_ c: Character) -> TelexTone? {
        toneLookup[lower(c)]?.tone
    }

    /// `c` (toneless, any case) with `tone` applied.
    static func applyTone(_ tone: TelexTone, to c: Character) -> Character {
        let base = toneless(c)
        guard let toned = baseToneTable[base]?[tone.tableIndex] else { return c }
        return matchCase(toned, like: c)
    }

    /// Canonical Telex keys that produce one toneless letter: `ư` → `uw`, `Đ` → `Dd`.
    static func telexKeys(for c: Character) -> String {
        let l = lower(c)
        let keys: String
        switch l {
        case "ă": keys = "aw"
        case "â": keys = "aa"
        case "ê": keys = "ee"
        case "ô": keys = "oo"
        case "ơ": keys = "ow"
        case "ư": keys = "uw"
        case "đ": keys = "dd"
        default: return String(c)
        }
        return c.isUppercase ? keys.prefix(1).uppercased() + keys.dropFirst() : keys
    }
}
