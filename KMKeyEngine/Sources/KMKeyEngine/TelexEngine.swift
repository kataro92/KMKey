import Foundation

public enum TelexKeyResult: Equatable, Sendable {
    case composing(display: String)
    case commit(text: String)
    case passThrough(text: String)
    case noop
}

public struct TelexEngine: Sendable {
    private(set) var buffer: String = ""

    public init() {}

    public var isEmpty: Bool { buffer.isEmpty }

    public var displayText: String {
        TelexTransform.compose(buffer)
    }

    public mutating func reset() {
        buffer = ""
    }

    public mutating func handle(character: Character) -> TelexKeyResult {
        if isWordBoundary(character) {
            if buffer.isEmpty {
                return .passThrough(text: String(character))
            }
            let committed = displayText + String(character)
            reset()
            return .commit(text: committed)
        }

        guard isTelexCharacter(character) else {
            if buffer.isEmpty {
                return .passThrough(text: String(character))
            }
            let committed = displayText + String(character)
            reset()
            return .commit(text: committed)
        }

        buffer.append(character.lowercased())
        return .composing(display: displayText)
    }

    public mutating func handleBackspace() -> TelexKeyResult {
        guard !buffer.isEmpty else { return .noop }
        buffer.removeLast()
        if buffer.isEmpty {
            return .composing(display: "")
        }
        return .composing(display: displayText)
    }

    public mutating func commitCurrent() -> TelexKeyResult {
        guard !buffer.isEmpty else { return .noop }
        let committed = displayText
        reset()
        return .commit(text: committed)
    }

    private func isTelexCharacter(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else {
            return false
        }
        let value = scalar.value
        if value >= 65 && value <= 90 { return true }
        if value >= 97 && value <= 122 { return true }
        return false
    }

    private func isWordBoundary(_ character: Character) -> Bool {
        character == " " || character == "\n" || character == "\t"
    }
}
