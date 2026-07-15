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
}

public enum TelexRules {
    public static let vowelTransforms: [(pattern: String, replacement: String)] = [
        ("dd", "đ"),
        ("uow", "ươ"),
        ("aw", "ă"),
        ("aa", "â"),
        ("ee", "ê"),
        ("oo", "ô"),
        ("ow", "ơ"),
        ("uw", "ư"),
    ]

    public static let toneOrder: [TelexTone] = [.sac, .huyen, .hoi, .nga, .nang]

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

    public static let strippedToneTable: [Character: Character] = {
        var map: [Character: Character] = [:]
        for (base, tones) in baseToneTable {
            for toned in tones {
                map[toned] = base
            }
        }
        return map
    }()
}
