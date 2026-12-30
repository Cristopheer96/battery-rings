import Foundation
import UserNotifications

// Avisa una vez cuando un dispositivo baja al umbral; se rearma al subir o al ponerse a cargar
@MainActor
final class LowBatteryAlerts: NSObject, UNUserNotificationCenterDelegate {
    static let enabledKey = "lowBatteryAlerts"
    static let thresholdKey = "lowBatteryThreshold"
    static let thresholds = [5, 10, 15, 20, 25]

    private let center = UNUserNotificationCenter.current()
    private var alerted: Set<String> = []

    override init() {
        super.init()
        UserDefaults.standard.register(defaults: [Self.enabledKey: true, Self.thresholdKey: 20])
        center.delegate = self
    }

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound]) { granted, error in
            log.info("avisos permitidos=\(granted) error=\(error?.localizedDescription ?? "ninguno", privacy: .public)")
        }
    }

    // Sin permiso de macOS los avisos no llegan aunque estén activados aquí
    static func blocked() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        log.info("avisos estado=\(status.rawValue)")
        return status != .authorized && status != .provisional
    }

    func check(_ devices: [Device]) {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: Self.enabledKey) else { alerted = []; return }
        let threshold = defaults.integer(forKey: Self.thresholdKey)

        // El Mac queda fuera: macOS ya avisa de su propia batería
        for device in devices where device.kind != .mac {
            guard let level = device.snapshot else { continue }
            if level.charging || level.percent > threshold {
                alerted.remove(device.id)
            } else if alerted.insert(device.id).inserted {
                notify(name: device.name, percent: level.percent)
            }
        }
    }

    private func notify(name: String, percent: Int) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Low battery")
        content.body = String(localized: "\(name) is at \(percent)%.")
        content.sound = .default
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)) { error in
            log.info("aviso \(name, privacy: .public) \(percent)% error=\(error?.localizedDescription ?? "ninguno", privacy: .public)")
        }
    }

    // Sin esto el aviso no se muestra si la app está al frente
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
