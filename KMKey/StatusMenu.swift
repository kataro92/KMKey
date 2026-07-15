import Cocoa

final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    private var hotkeyManager: HotkeyManager?
    private let toggleItem = NSMenuItem(title: "", action: #selector(toggleKeyboard), keyEquivalent: "")

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusItem()
        registerHotkey()
        refreshAppearance()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshAppearance),
            name: .kmKeyModeDidChange,
            object: nil
        )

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

        statusItem.menu = menu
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
        Task { @MainActor in
            SettingsWindowController.shared.show()
        }
    }

    @objc private func quit() {
        TelexEventTap.shared.stop()
        NSApp.terminate(nil)
    }

    @objc private func refreshAppearance() {
        let isVietnamese = InputModeController.isVietnamese
        statusItem.button?.title = isVietnamese ? "VI" : "EN"
        toggleItem.title = isVietnamese ? "🇺🇸 English" : "🇻🇳 Vietnamese"
    }

    @objc private func openMenuForAutomation() {
        DispatchQueue.main.async {
            self.statusItem.button?.performClick(nil)
        }
    }
}
