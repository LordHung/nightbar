import Foundation
import ServiceManagement

/// Wraps SMAppService.mainApp for the "Launch at login" toggle (macOS 13+).
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status != .notRegistered {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            NSLog("nightbar: LoginItem.setEnabled(\(enabled)) failed: \(error)")
        }
    }
}
