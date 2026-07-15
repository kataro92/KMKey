import ApplicationServices
import Cocoa

enum InputModeController {
    private static let modeKey = "KMKey.inputMode"
    private static nonisolated(unsafe) var didPromptAccessibility = false

    enum Mode: String {
        case english = "EN"
        case vietnamese = "VI"
    }

    static var currentMode: Mode {
        get {
            let raw = UserDefaults.standard.string(forKey: modeKey) ?? Mode.english.rawValue
            return Mode(rawValue: raw) ?? .english
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: modeKey)
            apply(newValue)
            NotificationCenter.default.post(name: .kmKeyModeDidChange, object: newValue)
        }
    }

    static var isVietnamese: Bool { currentMode == .vietnamese }

    static func toggle() {
        let from = currentMode.rawValue
        let sw = KMKeyStopwatch()
        KMKeyLog.info("toggle begin from=\(from)")
        currentMode = isVietnamese ? .english : .vietnamese
        KMKeyLog.timed("toggle", durationMs: sw.elapsedMs, thresholdMs: 20, detail: "to=\(currentMode.rawValue)")
    }

    static func setupOnLaunch() {
        KMKeyLog.startSession()
        observeAutomationNotifications()

        // Install/register IME once at launch (never on every mode toggle — that was ~930ms).
        DispatchQueue.global(qos: .utility).async {
            let sw = KMKeyStopwatch()
            _ = InputMethodInstaller.ensureInstalled()
            KMKeyLog.timed("ensureInstalled.async", durationMs: sw.elapsedMs, thresholdMs: 100)
        }

        let tapSW = KMKeyStopwatch()
        if TelexEventTap.shared.start() {
            KMKeyLog.timed("eventTap.start", durationMs: tapSW.elapsedMs, thresholdMs: 20, detail: "ok")
        } else {
            KMKeyLog.error("eventTap.start failed — Accessibility missing/stale")
        }

        apply(currentMode)
        KMKeyLog.info("launch complete mode=\(currentMode.rawValue)")
    }

    /// Allows UI tests to force EN/VI without synthesizing Control+Shift.
    private static func observeAutomationNotifications() {
        let center = DistributedNotificationCenter.default()
        center.addObserver(
            forName: Notification.Name("com.kataro92.KMKey.setMode"),
            object: nil,
            queue: .main
        ) { note in
            let raw = (note.userInfo?["mode"] as? String)
                ?? (note.object as? String)
                ?? ""
            switch raw.uppercased() {
            case "VI", "VIETNAMESE":
                KMKeyLog.info("automation setMode=VI")
                currentMode = .vietnamese
            case "EN", "ENGLISH":
                KMKeyLog.info("automation setMode=EN")
                currentMode = .english
            case "TOGGLE":
                toggle()
            case "SETTINGS":
                KMKeyLog.info("automation showSettings")
                Task { @MainActor in
                    SettingsWindowController.shared.show()
                }
            default:
                KMKeyLog.warn("automation setMode ignored raw=\(raw)")
            }
        }
    }

    private static func apply(_ mode: Mode) {
        let sw = KMKeyStopwatch()
        switch mode {
        case .english:
            TelexEventTap.shared.disableTelex()
            if !TelexEventTap.shared.isRunning {
                _ = TelexEventTap.shared.start()
            }
            // Do not call TIS switch — CGEvent mode is the active path.

        case .vietnamese:
            if TelexEventTap.shared.enableTelex() {
                KMKeyLog.timed("apply.VI", durationMs: sw.elapsedMs, thresholdMs: 20)
                return
            }

            KMKeyLog.error("enableTelex failed")
            if !didPromptAccessibility {
                didPromptAccessibility = true
                promptForMissingAccessibility()
            }
            revertToEnglish()
        }
        KMKeyLog.timed("apply.\(mode.rawValue)", durationMs: sw.elapsedMs, thresholdMs: 20)
    }

    private static func revertToEnglish() {
        UserDefaults.standard.set(Mode.english.rawValue, forKey: modeKey)
        NotificationCenter.default.post(name: .kmKeyModeDidChange, object: Mode.english)
        KMKeyLog.warn("reverted to EN")
    }

    private static func promptForMissingAccessibility() {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "Accessibility permission required"
            alert.informativeText = """
            KMKey needs Accessibility to toggle with Control+Shift and type Telex.

            If KMKey is already listed and enabled:
            1. Remove KMKey from the list
            2. Click Open Settings below and add KMKey again
            3. Quit and reopen KMKey
            """
            alert.addButton(withTitle: "Open Settings")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(
                    URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                )
            }
        }
    }
}

extension Notification.Name {
    static let kmKeyModeDidChange = Notification.Name("KMKeyModeDidChange")
}
