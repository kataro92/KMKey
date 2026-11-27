import Foundation

public enum TelexKeyResult: Equatable, Sendable {
    case composing(display: String)
    case commit(text: String)
    case passThrough(text: String)
    case noop
}

/// Word-level Telex engine: letters compose, anything else commits the word.
public struct TelexEngine: Sendable {
    private var composer: TelexComposer

    public init(options: TelexOptions = TelexOptions()) {
        composer = TelexComposer(options: options)
    }

    public var options: TelexOptions {
        get { composer.options }
        set { composer.options = newValue }
    }

    public var isEmpty: Bool { composer.isEmpty }

    public var displayText: String { composer.display }

    public mutating func reset() {
        composer.reset()
    }

    /// - Parameter character: the typed character, case preserved (`A` for Shift+a).
    public mutating func handle(character: Character) -> TelexKeyResult {
        guard Self.isTelexLetter(character) else {
            if composer.isEmpty {
                return .passThrough(text: String(character))
            }
            let committed = composer.commitText + String(character)
            reset()
            return .commit(text: committed)
        }

        composer.process(character)
        return .composing(display: composer.display)
    }

    public mutating func handleBackspace() -> TelexKeyResult {
        guard !composer.isEmpty else { return .noop }
        composer.backspace()
        return .composing(display: composer.display)
    }

    public mutating func commitCurrent() -> TelexKeyResult {
        guard !composer.isEmpty else { return .noop }
        let committed = composer.commitText
        reset()
        return .commit(text: committed)
    }

    static func isTelexLetter(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else {
            return false
        }
        let value = scalar.value
        return (65...90).contains(value) || (97...122).contains(value)
    }
}

/// Convenience for tests and tools.
public enum TelexTransform {
    /// Screen text after typing `raw` (no commit).
    public static func compose(_ raw: String, options: TelexOptions = TelexOptions()) -> String {
        var composer = TelexComposer(options: options)
        composer.type(raw)
        return composer.display
    }

    /// Text after typing `raw` and ending the word.
    public static func commit(_ raw: String, options: TelexOptions = TelexOptions()) -> String {
        var composer = TelexComposer(options: options)
        composer.type(raw)
        return composer.commitText
    }
}
