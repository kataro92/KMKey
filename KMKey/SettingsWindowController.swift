import Cocoa
import ServiceManagement

@MainActor
final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()

    private let openAtLoginCheckbox = NSButton(
        checkboxWithTitle: "Start KMKey at login",
        target: nil,
        action: nil
    )
    private let statusLabel = NSTextField(labelWithString: "")

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "KMKey Settings"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        window.contentView = buildContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildContent() -> NSView {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 360, height: 280))

        let title = NSTextField(labelWithString: "General")
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        title.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(title)

        openAtLoginCheckbox.target = self
        openAtLoginCheckbox.action = #selector(toggleOpenAtLogin(_:))
        openAtLoginCheckbox.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(openAtLoginCheckbox)

        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(statusLabel)

        let separator = NSBox()
        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(separator)

        let aboutTitle = NSTextField(labelWithString: "About")
        aboutTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        aboutTitle.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(aboutTitle)

        let aboutBody = NSTextField(wrappingLabelWithString: aboutText())
        aboutBody.font = .systemFont(ofSize: 12)
        aboutBody.textColor = .labelColor
        aboutBody.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(aboutBody)

        let githubButton = NSButton(title: "GitHub", target: self, action: #selector(openGitHub))
        githubButton.bezelStyle = .rounded
        githubButton.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(githubButton)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: root.topAnchor, constant: 20),
            title.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),

            openAtLoginCheckbox.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 12),
            openAtLoginCheckbox.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            openAtLoginCheckbox.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -20),

            statusLabel.topAnchor.constraint(equalTo: openAtLoginCheckbox.bottomAnchor, constant: 4),
            statusLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 42),
            statusLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),

            separator.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 16),
            separator.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            separator.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),

            aboutTitle.topAnchor.constraint(equalTo: separator.bottomAnchor, constant: 16),
            aboutTitle.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),

            aboutBody.topAnchor.constraint(equalTo: aboutTitle.bottomAnchor, constant: 8),
            aboutBody.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            aboutBody.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),

            githubButton.topAnchor.constraint(equalTo: aboutBody.bottomAnchor, constant: 12),
            githubButton.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            githubButton.bottomAnchor.constraint(lessThanOrEqualTo: root.bottomAnchor, constant: -20),
        ])

        return root
    }

    private func aboutText() -> String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        return """
        KMKey — Vietnamese Telex for macOS
        Version \(version)

        Developed by Phạm Huy Đức
        MIT License
        """
    }

    private func refresh() {
        openAtLoginCheckbox.state = LaunchAtLogin.isEnabled ? .on : .off
        switch SMAppService.mainApp.status {
        case .enabled:
            statusLabel.stringValue = "KMKey will open when you log in."
        case .requiresApproval:
            statusLabel.stringValue = "Allow KMKey in System Settings → General → Login Items."
        case .notFound:
            statusLabel.stringValue = "Move KMKey to /Applications, then try again."
        case .notRegistered:
            statusLabel.stringValue = ""
        @unknown default:
            statusLabel.stringValue = ""
        }
    }

    @objc private func toggleOpenAtLogin(_ sender: NSButton) {
        let enable = sender.state == .on
        if !LaunchAtLogin.setEnabled(enable) {
            sender.state = LaunchAtLogin.isEnabled ? .on : .off
            let alert = NSAlert()
            alert.messageText = "Could not update login item"
            alert.informativeText = """
            Move KMKey.app to /Applications and allow it under \
            System Settings → General → Login Items if prompted.
            """
            alert.alertStyle = .warning
            alert.runModal()
        }
        refresh()
    }

    @objc private func openGitHub() {
        if let url = URL(string: "https://github.com/kataro92/KMKey") {
            NSWorkspace.shared.open(url)
        }
    }
}
