import Foundation
import IOKit.ps

// Batería interna del Mac (nil en equipos de escritorio)
enum MacBattery {
    static func read() -> Device? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = info[kIOPSCurrentCapacityKey] as? Int,
                  let max = info[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            let plugged = info[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            return Device(
                id: "mac",
                name: Host.current().localizedName ?? "Mac",
                kind: .mac,
                main: Level(percent: current * 100 / max, charging: plugged),
                detail: plugged ? String(localized: "Plugged in") : nil
            )
        }
        return nil
    }
}
