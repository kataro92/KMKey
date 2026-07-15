import Foundation
import ServiceManagement

enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status == .enabled { return true }
                try SMAppService.mainApp.register()
            } else {
                if SMAppService.mainApp.status == .notRegistered { return true }
                try SMAppService.mainApp.unregister()
            }
            KMKeyLog.info("launchAtLogin set enabled=\(enabled) status=\(SMAppService.mainApp.status.rawValue)")
            return true
        } catch {
            KMKeyLog.error("launchAtLogin failed: \(error.localizedDescription)")
            return false
        }
    }
}
