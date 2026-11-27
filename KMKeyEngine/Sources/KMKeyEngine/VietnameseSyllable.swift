import Foundation

/// Structure of one (possibly incomplete) syllable: initial + nucleus + final + rest.
/// Indices refer to the letter array the parts were computed from.
struct SyllableParts: Equatable {
    var initial: Range<Int>
    var nucleus: Range<Int>
    var final: Range<Int>
    /// Anything after the final consonant (e.g. the `e` in `tone`) — never valid Vietnamese.
    var rest: Range<Int>
}

/// Vietnamese spelling rules used for tone placement and English fallback.
enum VietnameseSpelling {
    static let initials: Set<String> = [
        "b", "c", "ch", "d", "đ", "g", "gh", "gi", "h", "k", "kh", "l", "m", "n", "ng", "ngh",
        "nh", "p", "ph", "qu", "r", "s", "t", "th", "tr", "v", "x",
    ]

    static let initialPrefixes: Set<String> = {
        var set: Set<String> = []
        for initial in initials {
            for length in 1...initial.count {
                set.insert(String(initial.prefix(length)))
            }
        }
        return set
    }()

    static let finals: Set<String> = ["c", "ch", "m", "n", "ng", "nh", "p", "t"]
    static let stopFinals: Set<String> = ["c", "ch", "p", "t"]

    /// Every vowel nucleus of standard Vietnamese, toneless, and whether a final consonant may follow.
    static let nuclei: [(text: [Character], allowsFinal: Bool)] = [
        ("a", true), ("ă", true), ("â", true), ("e", true), ("ê", true), ("i", true),
        ("o", true), ("ô", true), ("ơ", true), ("u", true), ("ư", true), ("y", true),
        ("ai", false), ("ao", false), ("au", false), ("âu", false), ("ay", false), ("ây", false),
        ("eo", false), ("êu", false), ("ia", false), ("iê", true), ("iu", false),
        ("oa", true), ("oă", true), ("oe", true), ("oi", false), ("oo", true), ("ôi", false),
        ("ơi", false), ("ua", false), ("uâ", true), ("uê", true), ("ui", false), ("uô", true),
        ("uơ", false), ("uy", true), ("ưa", false), ("ưi", false), ("ươ", true), ("ưu", false),
        ("yê", true),
        ("iêu", false), ("yêu", false), ("oai", false), ("oay", false), ("oao", false),
        ("oeo", false), ("uây", false), ("uôi", false), ("ươi", false), ("ươu", false),
        ("uya", false), ("uyê", true), ("uyu", false),
    ].map { (Array($0.0), $0.1) }

    /// Multi-vowel nuclei that never end a syllable (`tiê`, `ươ`, `hoă` are unfinished words).
    static let requiresFinal: Set<[Character]> = Set(
        ["iê", "yê", "uô", "ươ", "uyê", "oă", "uâ"].map { Array($0) }
    )

    static func parse(_ letters: [Character]) -> SyllableParts {
        let l = letters.map(TelexRules.toneless)
        let n = l.count
        var i = 0
        while i < n && !TelexRules.isVowel(l[i]) { i += 1 }
        let consonantRun = i

        // qu / gi onsets: the u / i is part of the initial consonant.
        if consonantRun == 1, l[0] == "q", i < n, l[i] == "u" {
            i = 2
        } else if consonantRun == 1, l[0] == "g", i + 1 < n, l[i] == "i", TelexRules.isVowel(l[i + 1]) {
            i = 2
        }
        let initial = 0..<i

        let nucleusStart = i
        while i < n && TelexRules.isVowel(l[i]) { i += 1 }
        let nucleus = nucleusStart..<i

        let finalStart = i
        while i < n && !TelexRules.isVowel(l[i]) { i += 1 }
        return SyllableParts(initial: initial, nucleus: nucleus, final: finalStart..<i, rest: i..<n)
    }

    /// Could `letters` still become a Vietnamese syllable by typing more keys?
    static func isValidPrefix(_ letters: [Character], tone: TelexTone?) -> Bool {
        check(letters, tone: tone, complete: false)
    }

    /// Is `letters` (with `tone`) a real Vietnamese syllable shape?
    static func isValidComplete(_ letters: [Character], tone: TelexTone?) -> Bool {
        check(letters, tone: tone, complete: true)
    }

    private static func check(_ letters: [Character], tone: TelexTone?, complete: Bool) -> Bool {
        guard !letters.isEmpty else { return true }
        let l = letters.map(TelexRules.toneless)
        let parts = parse(letters)
        guard parts.rest.isEmpty else { return false }

        let initial = String(l[parts.initial])
        if parts.nucleus.isEmpty {
            // Consonants only (t, th, ngh, qu, …).
            return parts.final.isEmpty && initialPrefixes.contains(initial)
        }

        guard initial.isEmpty || initials.contains(initial) else { return false }

        let nucleus = Array(l[parts.nucleus])
        let firstVowel = TelexRules.plain(nucleus[0])
        switch initial {
        case "k", "gh", "ngh":
            guard "eiy".contains(firstVowel) else { return false }
        case "c", "ng":
            guard !"ei".contains(firstVowel) else { return false }
        case "g":
            guard firstVowel != "e" else { return false }
        default:
            break
        }

        let final = String(l[parts.final])
        let hasFinal = !final.isEmpty
        if hasFinal {
            guard finals.contains(final) else { return false }
            if stopFinals.contains(final), let tone, tone != .sac, tone != .nang {
                return false
            }
        }

        return nuclei.contains { candidate in
            if hasFinal && !candidate.allowsFinal { return false }
            if complete && !hasFinal && requiresFinal.contains(candidate.text) { return false }
            if complete || hasFinal {
                guard candidate.text.count == nucleus.count else { return false }
            } else {
                guard candidate.text.count >= nucleus.count else { return false }
            }
            for (typed, target) in zip(nucleus, candidate.text) {
                if complete {
                    guard typed == target else { return false }
                } else {
                    // Unmarked letters may still receive â/ơ/… later (free marking).
                    guard typed == target || typed == TelexRules.plain(target) else { return false }
                }
            }
            return true
        }
    }

    /// `qu` with no vowel yet: a tone typed now sits on the u until the vowel arrives (`qusa` → quá).
    static func isQuGlideOnly(_ letters: [Character]) -> Bool {
        letters.count == 2 && letters.map(TelexRules.plain) == ["q", "u"]
    }

    /// Index of the vowel that carries the tone mark.
    /// - Parameter modern: `hoà`/`thuỷ`/`khoẻ` instead of classic `hòa`/`thủy`/`khỏe`.
    static func toneIndex(in letters: [Character], modern: Bool) -> Int? {
        let parts = parse(letters)
        let nucleus = parts.nucleus
        guard !nucleus.isEmpty else { return isQuGlideOnly(letters) ? 1 : nil }
        let l = letters.map(TelexRules.toneless)

        // ă â ê ô ơ ư always carry the tone (last one wins: ươ → ơ, uyê → ê).
        if let marked = nucleus.last(where: { "ăâêôơư".contains(l[$0]) }) {
            return marked
        }

        let plain = String(nucleus.map { TelexRules.plain(l[$0]) })
        switch nucleus.count {
        case 1:
            return nucleus.lowerBound
        case 2:
            if !parts.final.isEmpty { return nucleus.lowerBound + 1 }
            if modern, ["oa", "oe", "uy"].contains(plain) { return nucleus.lowerBound + 1 }
            return nucleus.lowerBound
        default:
            if plain.hasPrefix("uye") { return nucleus.lowerBound + 2 }
            return nucleus.lowerBound + 1
        }
    }
}
