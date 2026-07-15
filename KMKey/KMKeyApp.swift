import Cocoa

@main
enum KMKeyMain {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = KMKeyAppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class KMKeyAppDelegate: NSObject, NSApplicationDelegate {
    private var statusMenuController: StatusMenuController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        InputModeController.setupOnLaunch()
        statusMenuController = StatusMenuController()
        KMKeyLog.info("UI ready")
    }

    func applicationWillTerminate(_ notification: Notification) {
        KMKeyLog.info("terminating")
        KMKeyLog.flush(sync: true)
        TelexEventTap.shared.stop()
        statusMenuController = nil
    }
}
