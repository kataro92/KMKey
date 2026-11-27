import Cocoa

@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private var hotkeyManager: HotkeyManager?
    private let toggleItem = NSMenuItem(title: "", action: #selector(toggleKeyboard), keyEquivalent: "")
    private let excludeItem = NSMenuItem(title: "", action: #selector(toggleExcludeFrontmostApp), keyEquivalent: "")

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusItem()
        registerHotkey()
        refreshAppearance()

        for name in [Notification.Name.kmKeyModeDidChange, .kmKeyFrontmostAppDidChange, .kmKeyExclusionsDidChange] {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(refreshAppearance),
                name: name,
                object: nil
            )
        }

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(openMenuForAutomation),
            name: Notification.Name("com.kataro92.KMKey.showMenu"),
            object: nil
        )
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
        button.toolTip = "KMKey Vietnamese Telex (Control+Shift to toggle)"

        let menu = NSMenu()

        toggleItem.target = self
        menu.addItem(toggleItem)

        excludeItem.target = self
        menu.addItem(excludeItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        statusItem.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshAppearance()
    }

    @objc private func toggleExcludeFrontmostApp() {
        guard let bundleID = FrontmostAppTracker.shared.bundleID,
              !AppExclusions.isBuiltIn(bundleID) else { return }
        AppExclusions.toggleUserExclusion(bundleID)
        refreshAppearance()
    }

    private func registerHotkey() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(toggleKeyboard),
            name: .kmKeyToggleHotkey,
            object: nil
        )
        hotkeyManager = HotkeyManager()
        hotkeyManager?.register()
    }

    @objc private func toggleKeyboard() {
        InputModeController.toggle()
        refreshAppearance()
    }

    @objc private func openSettings() {
        SettingsWindowController.shared.show()
    }

    @objc private func quit() {
        TelexEventTap.shared.stop()
        NSApp.terminate(nil)
    }

    @objc private func refreshAppearance() {
        let isVietnamese = InputModeController.isVietnamese
        let excluded = FrontmostAppTracker.shared.isExcluded
        // "VI⏸": Vietnamese mode, but the current app gets raw keys (remote desktop / VM / opted out).
        statusItem.button?.title = isVietnamese ? (excluded ? "VI⏸" : "VI") : "EN"
        toggleItem.title = isVietnamese ? "🇺🇸 English" : "🇻🇳 Vietnamese"

        let tracker = FrontmostAppTracker.shared
        if let bundleID = tracker.bundleID {
            let name = tracker.name ?? bundleID
            if AppExclusions.isBuiltIn(bundleID) {
                excludeItem.title = "Off in \(name) (remote / VM — use its own IME)"
                excludeItem.state = .on
                excludeItem.isEnabled = false
                excludeItem.action = nil
            } else {
                excludeItem.title = "Turn off in \(name)"
                excludeItem.state = AppExclusions.userExcluded.contains(bundleID) ? .on : .off
                excludeItem.isEnabled = true
                excludeItem.action = #selector(toggleExcludeFrontmostApp)
            }
            excludeItem.isHidden = false
        } else {
            excludeItem.isHidden = true
        }
    }

    @objc private func openMenuForAutomation() {
        statusItem.button?.performClick(nil)
    }
}
