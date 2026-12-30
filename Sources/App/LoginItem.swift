import Foundation
import ServiceManagement

// Arranque al iniciar sesión: con la app cerrada los widgets se quedan con datos viejos
enum LoginItem {
    private static let configuredKey = "loginItemConfigured"

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    // Solo la primera vez; después manda lo que se elija en el panel
    static func enableOnFirstLaunch() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: configuredKey) else { return }
        defaults.set(true, forKey: configuredKey)
        set(true)
    }

    static func set(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log.error("inicio de sesión error=\(error.localizedDescription, privacy: .public)")
        }
        log.info("inicio de sesión estado=\(SMAppService.mainApp.status.rawValue)")
    }
}
