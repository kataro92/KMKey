import Carbon.HIToolbox
import Cocoa
import IMKSwift
import KMKeyEngine

@objc(KMKeyInputController)
public final class KMKeyInputController: IMKInputSessionController {
    private var engine = TelexEngine()

    public override func composedString(_ sender: any IMKTextInput) -> Any? {
        engine.displayText
    }

    public override func inputText(
        _ string: String,
        key keyCode: Int,
        modifiers flags: UInt,
        client sender: any IMKTextInput
    ) -> Bool {
        if keyCode == kVK_Escape {
            engine.reset()
            cancelComposition()
            return true
        }

        if keyCode == kVK_Return || keyCode == kVK_ANSI_KeypadEnter {
            return commitCurrentComposition(to: sender)
        }

        if keyCode == kVK_Delete || keyCode == kVK_ForwardDelete {
            switch engine.handleBackspace() {
            case .composing:
                updateComposition()
                return true
            case .noop:
                return false
            default:
                return false
            }
        }

        guard let character = string.first, string.count == 1 else {
            return false
        }

        switch engine.handle(character: character) {
        case .composing:
            updateComposition()
            return true
        case .commit(let text):
            engine.reset()
            cancelComposition()
            sender.insertText(text, replacementRange: replacementRange())
            return true
        case .passThrough(let text):
            if engine.isEmpty {
                return false
            }
            engine.reset()
            cancelComposition()
            sender.insertText(text, replacementRange: replacementRange())
            return true
        case .noop:
            return false
        }
    }

    public override func deactivateServer(_ sender: any IMKTextInput) {
        _ = commitCurrentComposition(to: sender)
        super.deactivateServer(sender)
    }

    @discardableResult
    private func commitCurrentComposition(to sender: any IMKTextInput) -> Bool {
        switch engine.commitCurrent() {
        case .commit(let text):
            cancelComposition()
            sender.insertText(text, replacementRange: replacementRange())
            return true
        case .noop:
            cancelComposition()
            return false
        default:
            return false
        }
    }
}
