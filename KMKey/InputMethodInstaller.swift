import Carbon
import Cocoa

enum InputMethodInstaller {
    private static let bundleFileName = "KMKeyInputMethod.inputmethod"
    private static let setupCompletedKey = "KMKey.inputMethodSetupCompleted"

    static var installedURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Input Methods/\(bundleFileName)", isDirectory: true)
    }

    @discardableResult
    static func ensureInstalled() -> Bool {
        do {
            guard let bundledURL = bundledInputMethodURL() else {
                NSLog("KMKey: bundled input method not found in %@", Bundle.main.bundlePath)
                if FileManager.default.fileExists(atPath: installedURL.path) {
                    return try registerAndEnable()
                }
                return false
            }

            try installBundledInputMethod(from: bundledURL)
            return try registerAndEnable()
        } catch {
            NSLog("KMKey: failed to install input method: %@", error.localizedDescription)
            return false
        }
    }

    private static func bundledInputMethodURL() -> URL? {
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent(bundleFileName, isDirectory: true),
            Bundle.main.url(forResource: "KMKeyInputMethod", withExtension: "inputmethod"),
            Bundle.main.bundleURL
                .deletingLastPathComponent()
                .appendingPathComponent(bundleFileName, isDirectory: true),
        ]

        for url in candidates.compactMap({ $0 }) {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
                return url
            }
        }
        return nil
    }

    private static func installBundledInputMethod(from source: URL) throws {
        let fileManager = FileManager.default
        let destinationDirectory = installedURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        if fileManager.fileExists(atPath: installedURL.path) {
            if shouldSkipCopy(from: source, installedAt: installedURL) {
                return
            }
            try fileManager.removeItem(at: installedURL)
        }

        try fileManager.copyItem(at: source, to: installedURL)
        NSLog("KMKey: copied input method to %@", installedURL.path)
    }

    private static func shouldSkipCopy(from source: URL, installedAt destination: URL) -> Bool {
        let sourceVersion = bundleVersion(at: source) ?? ""
        let installedVersion = bundleVersion(at: destination) ?? ""
        return !sourceVersion.isEmpty && sourceVersion == installedVersion
    }

    private static func bundleVersion(at url: URL) -> String? {
        let infoURL = url.appendingPathComponent("Contents/Info.plist")
        guard
            let data = try? Data(contentsOf: infoURL),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else {
            return nil
        }
        return plist["CFBundleVersion"] as? String
    }

    private static func registerAndEnable() throws -> Bool {
        let status = TISRegisterInputSource(installedURL as CFURL)
        guard status == noErr else {
            throw InstallError.registerFailed(status)
        }

        guard let source = waitForKMKeySource() else {
            throw InstallError.sourceNotFound
        }

        if !isSourceEnabled(source) {
            let enableStatus = TISEnableInputSource(source)
            guard enableStatus == noErr else {
                throw InstallError.enableFailed(enableStatus)
            }
        }

        UserDefaults.standard.set(true, forKey: setupCompletedKey)
        NSLog("KMKey: input method registered and enabled")
        return true
    }

    private static func waitForKMKeySource() -> TISInputSource? {
        for attempt in 0..<10 {
            if let source = findKMKeySource() {
                return source
            }
            if attempt < 9 {
                Thread.sleep(forTimeInterval: 0.1)
            }
        }
        return nil
    }

    static func findKMKeySource() -> TISInputSource? {
        let filter = [kTISPropertyBundleID as String: InputSourceManager.kmKeyBundleID] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] else {
            return nil
        }
        return list.first { sourceBundleID($0) == InputSourceManager.kmKeyBundleID }
    }

    private static func isSourceEnabled(_ source: TISInputSource) -> Bool {
        guard let unmanaged = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsEnabled) else {
            return false
        }
        let value = Unmanaged<CFBoolean>.fromOpaque(unmanaged).takeUnretainedValue()
        return CFBooleanGetValue(value)
    }

    private static func sourceBundleID(_ source: TISInputSource) -> String? {
        guard let unmanaged = TISGetInputSourceProperty(source, kTISPropertyBundleID) else {
            return nil
        }
        return Unmanaged<CFString>.fromOpaque(unmanaged).takeUnretainedValue() as String
    }

    enum InstallError: LocalizedError {
        case registerFailed(OSStatus)
        case sourceNotFound
        case enableFailed(OSStatus)

        var errorDescription: String? {
            switch self {
            case .registerFailed(let status):
                "TISRegisterInputSource failed (\(status))"
            case .sourceNotFound:
                "KMKey input source was not found after registration"
            case .enableFailed(let status):
                "TISEnableInputSource failed (\(status))"
            }
        }
    }
}
