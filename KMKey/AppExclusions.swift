import Cocoa

/// Apps where KMKey must not transform keys.
///
/// Remote-desktop and VM clients forward *key codes* to the other machine, not the Unicode text
/// KMKey synthesizes, so every injected `ế`/`ư` arrived there as the `a` key (`aaaa`). In these
/// apps KMKey passes the physical keys through untouched so the remote side's own Vietnamese
/// input method (Unikey, EVKey, …) works.
enum AppExclusions {
    private static let userKey = "KMKey.excludedApps"

    /// Built-in bundle-ID prefixes (remote desktop, screen sharing, virtual machines).
    static let builtInPrefixes: [String] = [
        "com.microsoft.rdc",            // Microsoft Remote Desktop / Windows App
        "com.apple.ScreenSharing",      // macOS Screen Sharing
        "com.apple.RemoteDesktop",      // Apple Remote Desktop
        "com.philandro.anydesk",        // AnyDesk
        "com.teamviewer.",              // TeamViewer
        "com.realvnc.",                 // VNC Viewer
        "com.tigervnc.",
        "com.carriez.rustdesk",         // RustDesk
        "com.carriez.RustDesk",
        "tv.parsec.",                   // Parsec
        "com.p5sys.jump",               // Jump Desktop
        "com.edovia.screens",           // Screens
        "com.nomachine.",               // NoMachine
        "com.citrix.",                  // Citrix Workspace
        "com.vmware.",                  // VMware Fusion / Horizon
        "com.parallels.",               // Parallels Desktop
        "com.utmapp.",                  // UTM
        "org.virtualbox.",              // VirtualBox
        "com.splashtop.",               // Splashtop
        "com.lemonmojo.RoyalTSX",       // Royal TSX
        "com.devolutions.",             // Remote Desktop Manager
        "com.amazon.workspaces",        // Amazon WorkSpaces
        "com.moonlight-stream.",        // Moonlight
        "com.google.chromeremotedesktop",
    ]

    static var userExcluded: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: userKey) ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: userKey) }
    }

    static func isBuiltIn(_ bundleID: String) -> Bool {
        builtInPrefixes.contains { bundleID.hasPrefix($0) }
    }

    static func isExcluded(_ bundleID: String?) -> Bool {
        guard let bundleID, !bundleID.isEmpty else { return false }
        return isBuiltIn(bundleID) || userExcluded.contains(bundleID)
    }

    /// Toggles a user exclusion (built-in ones cannot be toggled off).
    static func toggleUserExclusion(_ bundleID: String) {
        var set = userExcluded
        if set.contains(bundleID) {
            set.remove(bundleID)
        } else {
            set.insert(bundleID)
        }
        userExcluded = set
        NotificationCenter.default.post(name: .kmKeyExclusionsDidChange, object: nil)
    }
}

/// Tracks the frontmost app so the event tap can check exclusions without IPC per keystroke.
final class FrontmostAppTracker: @unchecked Sendable {
    static let shared = FrontmostAppTracker()

    private let lock = NSLock()
    private var _bundleID: String?
    private var _name: String?
    private var _excluded = false

    private init() {
        update(NSWorkspace.shared.frontmostApplication)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.update(app)
        }
        NotificationCenter.default.addObserver(
            forName: .kmKeyExclusionsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.update(NSWorkspace.shared.frontmostApplication)
        }
    }

    var bundleID: String? { lock.withLock { _bundleID } }
    var name: String? { lock.withLock { _name } }
    var isExcluded: Bool { lock.withLock { _excluded } }

    private func update(_ app: NSRunningApplication?) {
        // Ignore KMKey itself (status menu / settings) so the previous app stays the target.
        if let app, app.bundleIdentifier == Bundle.main.bundleIdentifier { return }
        let bundleID = app?.bundleIdentifier
        lock.withLock {
            _bundleID = bundleID
            _name = app?.localizedName
            _excluded = AppExclusions.isExcluded(bundleID)
        }
        NotificationCenter.default.post(name: .kmKeyFrontmostAppDidChange, object: nil)
    }
}

extension Notification.Name {
    static let kmKeyExclusionsDidChange = Notification.Name("KMKeyExclusionsDidChange")
    static let kmKeyFrontmostAppDidChange = Notification.Name("KMKeyFrontmostAppDidChange")
    static let kmKeyTypingOptionsDidChange = Notification.Name("KMKeyTypingOptionsDidChange")
}
