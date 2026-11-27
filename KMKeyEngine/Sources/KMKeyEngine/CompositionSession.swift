import Foundation

/// Mirrors TelexEventTap composition tracking without CGEvent I/O.
/// `screen` is what the user should see after each key.
public struct CompositionSession: Sendable {
    public private(set) var engine = TelexEngine()
    public private(set) var lastDisplay = ""
    public private(set) var screen = ""

    public init(options: TelexOptions = TelexOptions()) {
        engine = TelexEngine(options: options)
    }

    /// `⌫` in `text` is a backspace.
    public static let backspaceKey: Character = "⌫"

    public mutating func reset() {
        engine.reset()
        lastDisplay = ""
        screen = ""
    }

    public mutating func type(_ text: String) {
        for character in text {
            if character == Self.backspaceKey {
                backspace()
            } else {
                handle(character)
            }
        }
    }

    public mutating func handle(_ character: Character) {
        switch engine.handle(character: character) {
        case .composing(let display):
            applyDisplay(display)
        case .commit(let text):
            if text.hasPrefix(lastDisplay), text.count == lastDisplay.count + 1,
               let boundary = text.last {
                screen += String(boundary)
                lastDisplay = ""
                return
            }
            applyDisplay(text)
            lastDisplay = ""
            engine.reset()
        case .passThrough(let text):
            engine.reset()
            lastDisplay = ""
            screen += text
        case .noop:
            break
        }
    }

    public mutating func backspace() {
        switch engine.handleBackspace() {
        case .composing(let display):
            applyDisplay(display)
        case .noop:
            if !lastDisplay.isEmpty {
                applyDisplay("")
            } else if !screen.isEmpty {
                screen.removeLast()
            }
        default:
            break
        }
    }

    private mutating func applyDisplay(_ display: String) {
        let shared = zip(lastDisplay, display).prefix(while: { $0 == $1 }).count
        let deleteCount = max(0, lastDisplay.count - shared)
        if deleteCount > 0, screen.count >= deleteCount {
            screen.removeLast(deleteCount)
        } else if deleteCount > 0 {
            screen = ""
        }
        screen += String(display.dropFirst(shared))
        lastDisplay = display
    }
}
