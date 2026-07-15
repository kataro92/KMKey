import Carbon
import Cocoa

enum InputSourceManager {
    static let kmKeyBundleID = "com.kataro92.inputmethod.KMKey"
    static let defaultEnglishBundleID = "com.apple.keylayout.US"
    private static let lastEnglishSourceKey = "KMKey.lastEnglishSourceID"

    static var isKMKeyActive: Bool {
        guard let current = currentInputSource() else { return false }
        return sourceBundleID(current) == kmKeyBundleID
    }

    static func toggleKeyboard() {
        if isKMKeyActive {
            activateEnglish()
        } else {
            activateKMKey()
        }
    }

    static func activateKMKey() {
        if let current = currentInputSource(), sourceBundleID(current) != kmKeyBundleID {
            UserDefaults.standard.set(sourceID(current), forKey: lastEnglishSourceKey)
        }
        selectInputSource(bundleID: kmKeyBundleID)
    }

    static func activateEnglish() {
        let savedID = UserDefaults.standard.string(forKey: lastEnglishSourceKey)
        if let savedID, let source = inputSource(for: savedID) {
            TISSelectInputSource(source)
            return
        }
        selectInputSource(bundleID: defaultEnglishBundleID)
    }

    static func openKeyboardSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private static func currentInputSource() -> TISInputSource? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return nil
        }
        return source
    }

    private static func selectInputSource(bundleID: String) {
        guard let sources = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
            return
        }

        for source in sources {
            if sourceBundleID(source) == bundleID {
                TISSelectInputSource(source)
                return
            }
        }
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
