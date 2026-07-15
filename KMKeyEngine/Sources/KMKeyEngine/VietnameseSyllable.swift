import Foundation

public struct VietnameseSyllable: Sendable, Equatable {
    public let raw: String
    public let composed: String

    public init(raw: String, composed: String) {
        self.raw = raw
        self.composed = composed
    }
}

public enum TelexTransform {
    public static func compose(_ rawInput: String) -> String {
        guard !rawInput.isEmpty else { return "" }

        var working = rawInput.lowercased()

        // z removes tone (may sit before final consonants: e.g. asz)
        if let zIndex = findToneKeyIndex(in: Array(working), key: "z") {
            var chars = Array(working)
            chars.remove(at: zIndex)
            return stripTone(from: compose(String(chars)))
        }

        let (stem, tone) = extractTone(from: working)
        var result = applyVowelTransforms(to: stem)
        if let tone {
            result = applyTone(tone, to: result)
        }
        return result
    }

    public static func applyVowelTransforms(to input: String) -> String {
        var result = input

        // Unikey-style undo: repeat the transform key to restore the literal form
        // (ooo → oo, uww → uw, aww → aw, …) so EN can be typed quickly in VI mode.
        let undoPatterns: [(pattern: String, placeholder: String)] = [
            ("ddd", "\u{E000}"),
            ("aaa", "\u{E001}"),
            ("eee", "\u{E002}"),
            ("ooo", "\u{E003}"),
            ("uoww", "\u{E004}"),
            ("aww", "\u{E005}"),
            ("oww", "\u{E006}"),
            ("uww", "\u{E007}"),
        ]
        let undoRestore: [(placeholder: String, literal: String)] = [
            ("\u{E000}", "dd"),
            ("\u{E001}", "aa"),
            ("\u{E002}", "ee"),
            ("\u{E003}", "oo"),
            ("\u{E004}", "uow"),
            ("\u{E005}", "aw"),
            ("\u{E006}", "ow"),
            ("\u{E007}", "uw"),
        ]

        for rule in undoPatterns {
            result = result.replacingOccurrences(of: rule.pattern, with: rule.placeholder)
        }

        for rule in TelexRules.vowelTransforms {
            result = result.replacingOccurrences(of: rule.pattern, with: rule.replacement)
        }

        for rule in undoRestore {
            result = result.replacingOccurrences(of: rule.placeholder, with: rule.literal)
        }

        return result
    }

    public static func stripTone(from input: String) -> String {
        String(input.map { TelexRules.strippedToneTable[$0] ?? $0 })
    }

    public static func applyTone(_ tone: TelexTone, to input: String) -> String {
        guard !input.isEmpty else { return input }

        let chars = Array(input)
        guard let index = toneVowelIndex(in: chars) else { return input }

        let base = stripBaseVowel(chars[index])
        guard let toned = TelexRules.baseToneTable[base]?[toneIndex(for: tone)] else {
            return input
        }

        var output = chars
        output[index] = toned
        return String(output)
    }

    /// Tone key (s/f/r/x/j) may appear anywhere after the first vowel (free marking):
    /// `vaix` and `vaxi` → vãi, `vieejt` → việt, `hofa` → hòa.
    /// Doubling the same tone key undoes it for fast EN typing: `loss` → los, `ass` → as.
    private static func extractTone(from input: String) -> (stem: String, tone: TelexTone?) {
        let chars = Array(input)
        guard chars.count > 1 else { return (input, nil) }

        for index in stride(from: chars.count - 1, through: 1, by: -1) {
            guard let tone = TelexTone(key: chars[index]) else { continue }
            let key = chars[index]

            // Count consecutive copies of this tone key ending at `index`.
            var runStart = index
            while runStart > 0 && chars[runStart - 1] == key {
                runStart -= 1
            }

            let before = chars[..<runStart]
            let after = chars[(index + 1)...]
            guard before.contains(where: { isVowel($0) }) else { continue }

            let count = index - runStart + 1
            if count % 2 == 1 {
                // Odd: apply tone once, consume the whole run.
                return (String(before + after), tone)
            }
            // Even: undo — keep count/2 literal keys, no tone.
            let literals = Array(repeating: key, count: count / 2)
            return (String(before + literals + after), nil)
        }
        return (input, nil)
    }

    private static func findToneKeyIndex(in chars: [Character], key: Character) -> Int? {
        for index in stride(from: chars.count - 1, through: 0, by: -1) {
            guard chars[index] == key else { continue }
            if index == 0 { return index }
            let before = chars[..<index]
            guard before.contains(where: { isVowel($0) }) else { continue }
            return index
        }
        return nil
    }

    private static func toneIndex(for tone: TelexTone) -> Int {
        switch tone {
        case .sac: 0
        case .huyen: 1
        case .hoi: 2
        case .nga: 3
        case .nang: 4
        }
    }

    private static func stripBaseVowel(_ char: Character) -> Character {
        TelexRules.strippedToneTable[char] ?? char
    }

    private static func isVowel(_ char: Character) -> Bool {
        let vowels = "aeiouyăâêôơư"
        return vowels.contains(stripBaseVowel(char))
    }

    /// Classic orthography tone placement (òa, úy — Unikey/OpenKey default).
    /// Tone goes on the main vowel of the cluster, not always the last letter.
    private static func toneVowelIndex(in chars: [Character]) -> Int? {
        let bases = chars.map { stripBaseVowel($0) }
        let text = String(bases)

        // ươ → tone on ơ
        if let range = text.range(of: "ươ") {
            return text.distance(from: text.startIndex, to: range.lowerBound) + 1
        }

        // Circumflex / horn / breve vowels take the tone.
        let marked = "ăâêôơư"
        for (index, base) in bases.enumerated() where marked.contains(base) {
            return index
        }

        // Onset gi/qu: i/u is consonant when another vowel follows.
        var start = 0
        if (text.hasPrefix("gi") || text.hasPrefix("qu")),
           bases.count > 2,
           isVowel(bases[2]) {
            start = 2
        }

        let slice = Array(bases[start...])
        let vowelText = String(slice)

        // Explicit clusters: (pattern, tone offset within pattern). Longest first.
        // Covers ai→a (vãi), ao→a, ia→i, iêu→ê, oai→a, …
        let clusters: [(pattern: String, offset: Int)] = [
            ("ươi", 1), ("ươu", 1), ("uôi", 1), ("iêu", 1), ("yêu", 1),
            ("oai", 1), ("oao", 1), ("oay", 1),
            ("uyê", 2),
            ("iê", 1), ("yê", 1), ("uô", 1),
            ("ai", 0), ("ao", 0), ("au", 0), ("ay", 0),
            ("eo", 0), ("êu", 0), ("iu", 0),
            ("oi", 0), ("ôi", 0), ("ơi", 0),
            ("ui", 0), ("ưi", 0), ("ưu", 0),
            ("ia", 0), ("ya", 0), ("ua", 0), ("ưa", 0),
        ]

        for cluster in clusters {
            if let range = vowelText.range(of: cluster.pattern) {
                let from = vowelText.distance(from: vowelText.startIndex, to: range.lowerBound)
                return start + from + cluster.offset
            }
        }

        // oa / oe / uy: classic — first vowel if open, second if there is a coda
        // (hòa vs hoạt, khỏe vs khoẻn-style, thủy vs thuyết handled via uyê above).
        for pair in ["oa", "oe", "uy"] {
            if let range = vowelText.range(of: pair) {
                let from = vowelText.distance(from: vowelText.startIndex, to: range.lowerBound)
                let pairEnd = start + from + 1
                let hasCoda = pairEnd + 1 < bases.count
                return start + from + (hasCoda ? 1 : 0)
            }
        }

        for index in stride(from: bases.count - 1, through: start, by: -1) where isVowel(bases[index]) {
            return index
        }

        for index in stride(from: start - 1, through: 0, by: -1) where index >= 0 && isVowel(bases[index]) {
            return index
        }

        return nil
    }
}
