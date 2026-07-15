import Carbon
import Cocoa

enum InputSourceManager {
    static let kmKeyBundleID = "com.kataro92.inputmethod.KMKey"
    static let defaultEnglishBundleID = "com.apple.keylayout.US"
    private static let lastEnglishSourceKey = "KMKey.lastEnglishSourceID"

    static func activateKMKeyIfPossible() {
        // TIS input source is not registered on this Mac; CGEvent Telex is the active path.
        // Avoid ensureInstalled/TIS here — it costs ~900ms and never succeeds.
        KMKeyLog.info("activateKMKey skipped (CGEvent mode)")
    }

    static func activateEnglishIfPossible() {
        // No-op: we do not switch system keyboard when using CGEvent Telex.
    }

    static func openKeyboardSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private static func currentInputSource() -> TISInputSource? {
        TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
    }

    @discardableResult
    private static func selectInputSource(bundleID: String) -> Bool {
        let filter = [kTISPropertyBundleID as String: bundleID] as CFDictionary
        guard let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] else {
            return false
        }

        guard let source = sources.first(where: { sourceBundleID($0) == bundleID }) else {
            return false
        }

        if !isSourceEnabled(source) {
            _ = TISEnableInputSource(source)
        }
        return TISSelectInputSource(source) == noErr
    }

    private static func isSourceEnabled(_ source: TISInputSource) -> Bool {
        guard let unmanaged = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsEnabled) else {
            return false
        }
        let value = Unmanaged<CFBoolean>.fromOpaque(unmanaged).takeUnretainedValue()
        return CFBooleanGetValue(value)
    }

    private static func inputSource(for id: String) -> TISInputSource? {
        guard let sources = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
            return nil
        }
        return sources.first { sourceID($0) == id }
    }

    private static func sourceID(_ source: TISInputSource) -> String? {
        guard let unmanaged = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
            return nil
        }
        return Unmanaged<CFString>.fromOpaque(unmanaged).takeUnretainedValue() as String
    }

    private static func sourceBundleID(_ source: TISInputSource) -> String? {
        guard let unmanaged = TISGetInputSourceProperty(source, kTISPropertyBundleID) else {
            return nil
        }
        return Unmanaged<CFString>.fromOpaque(unmanaged).takeUnretainedValue() as String
    }
}
