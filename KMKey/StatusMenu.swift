import Cocoa

@MainActor
final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    private var hotkeyManager: HotkeyManager?
    private let modeMenuItem = NSMenuItem(title: "Mode: EN", action: nil, keyEquivalent: "")

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusItem()
        registerHotkey()
        refreshModeLabel()
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.title = "KMKey"
        button.toolTip = "KMKey Vietnamese Telex (Control+Shift to toggle)"

        let menu = NSMenu()
        modeMenuItem.isEnabled = false
        menu.addItem(modeMenuItem)
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Toggle EN / VI (Control+Shift)",
            action: #selector(toggleKeyboard),
            keyEquivalent: ""
        )
        menu.addItem(
            withTitle: "Open Keyboard Settings…",
            action: #selector(openKeyboardSettings),
            keyEquivalent: ""
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit KMKey",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        menu.items.dropFirst().forEach { $0.target = self }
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
        InputSourceManager.toggleKeyboard()
        refreshModeLabel()
    }

    @objc private func openKeyboardSettings() {
        InputSourceManager.openKeyboardSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func refreshModeLabel() {
        let mode = InputSourceManager.isKMKeyActive ? "VI" : "EN"
        modeMenuItem.title = "Mode: \(mode)"
        statusItem.button?.title = "KMKey \(mode)"
    }
}
