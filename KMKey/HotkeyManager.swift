import Cocoa

/// Hotkey is handled by TelexEventTap (CGEvent flagsChanged for Control+Shift).
/// This class is kept as a no-op shell so StatusMenu can still call register().
final class HotkeyManager: @unchecked Sendable {
    func register() {
        // Control+Shift is detected in TelexEventTap via flagsChanged.
        // Carbon RegisterEventHotKey does not support modifier-only shortcuts on modern macOS.
        _ = TelexEventTap.shared.start()
    }

    func unregister() {}
}

extension Notification.Name {
    static let kmKeyToggleHotkey = Notification.Name("KMKeyToggleHotkey")
}
