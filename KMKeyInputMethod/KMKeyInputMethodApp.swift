import Cocoa
import IMKSwift

@main
@MainActor
final class KMKeyInputMethodApp: NSObject, NSApplicationDelegate {
    private var server: IMKServer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let connectionName = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String
            ?? "\(Bundle.main.bundleIdentifier!)_Connection"

        server = IMKServer(
            name: connectionName,
            controllerClass: KMKeyInputController.self,
            delegateClass: nil
        )
    }
}
