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

        if working.last == "z" {
            working.removeLast()
            return TelexTransform.stripTone(from: compose(working))
        }

        var tone: TelexTone?
        if let last = working.last, let parsedTone = TelexTone(key: last), working.count > 1 {
            tone = parsedTone
            working.removeLast()
        }

        var result = applyVowelTransforms(to: working)

        if let tone {
            result = applyTone(tone, to: result)
        }

        return result
    }

    public static func applyVowelTransforms(to input: String) -> String {
        var result = input
        for rule in TelexRules.vowelTransforms {
            result = result.replacingOccurrences(of: rule.pattern, with: rule.replacement)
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
        let vowels = "aeiouyăâêôơưáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ"
        return vowels.contains(char)
    }

    private static func toneVowelIndex(in chars: [Character]) -> Int? {
        let lowered = String(chars)

        if lowered.contains("ươ") {
            for (index, char) in chars.enumerated() where char == "ơ" {
                return index
            }
        }

        let markedPriority = "ăâêôơư"
        for (index, char) in chars.enumerated() {
            let base = stripBaseVowel(char)
            if markedPriority.contains(base), !lowered.contains("ươ") || char != "ư" {
                return index
            }
        }

        if lowered.hasPrefix("gi") || lowered.hasPrefix("qu") {
            for index in chars.indices where index >= 2 && isVowel(chars[index]) {
                return index
            }
        }

        if let range = lowered.range(of: "oa") {
            return lowered.distance(from: lowered.startIndex, to: range.upperBound) - 1
        }
        if let range = lowered.range(of: "oe") {
            return lowered.distance(from: lowered.startIndex, to: range.upperBound) - 1
        }
        if let range = lowered.range(of: "uy") {
            return lowered.distance(from: lowered.startIndex, to: range.upperBound) - 1
        }

        for index in chars.indices.reversed() where isVowel(chars[index]) {
            return index
        }

        return nil
    }
}
