import Foundation
import ServiceManagement

/// Wraps `SMAppService` so the settings UI can toggle launch at login.
@MainActor
final class LaunchAtLogin: ObservableObject {
    @Published private(set) var isEnabled = false
    @Published private(set) var message: String?

    init() { refresh() }

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        message = status == .requiresApproval ? "Approve DuckBar in System Settings › General › Login Items." : nil
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            refresh()
            message = Bundle.main.bundleURL.pathExtension == "app"
                ? "Couldn’t change the login item: \(error.localizedDescription)"
                : "Launch at login is available when DuckBar runs from its app bundle."
        }
    }
}
