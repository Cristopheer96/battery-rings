import Foundation
import IOBluetooth
import IOKit

struct PairedDevice {
    let id: String
    let name: String
    let vendorID: Int
    let productID: Int
    let connected: Bool
    let kind: DeviceKind
    // Con niveles solo si está conectado al Mac y reporta batería
    var device: Device?
}

// Accesorios enlazados al Mac. IOBluetooth no es seguro entre hilos: llamar en el principal.
enum BluetoothDevices {
    static let appleVendor = 0x004C

    static func read() -> [PairedDevice] {
        let hid = hidBatteries()
        let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        return devices.compactMap { bt in
            guard let address = bt.addressString?.lowercased() else { return nil }
            let name = bt.name ?? address
            let vendor = number(bt, "vendorID") ?? 0
            let product = number(bt, "productID") ?? 0
            let kind = kind(name: name, vendor: vendor, product: product, major: bt.deviceClassMajor)
            var paired = PairedDevice(id: address, name: name, vendorID: vendor, productID: product,
                                      connected: bt.isConnected(), kind: kind)
            guard paired.connected else { return paired }

            var device = Device(id: address, name: name, kind: kind)
            device.left = percent(bt, "batteryPercentLeft")
            device.right = percent(bt, "batteryPercentRight")
            device.caseLevel = percent(bt, "batteryPercentCase")
            if device.left == nil, device.right == nil {
                device.main = percent(bt, "batteryPercentSingle")
                    ?? percent(bt, "batteryPercentCombined")
                    ?? hid[address].map { Level(percent: $0) }
            }
            if device.hasLevels { paired.device = device }
            return paired
        }
    }

    // Selectores privados de IOBluetoothDevice; se leen por KVC solo si existen
    private static func number(_ device: IOBluetoothDevice, _ key: String) -> Int? {
        guard device.responds(to: Selector((key))) else { return nil }
        return (device.value(forKey: key) as? NSNumber)?.intValue
    }

    private static func percent(_ device: IOBluetoothDevice, _ key: String) -> Level? {
        guard let value = number(device, key), (1...100).contains(value) else { return nil }
        return Level(percent: value)
    }

    // Teclados, ratones y trackpads publican su batería en el registro de IOKit
    private static func hidBatteries() -> [String: Int] {
        var result: [String: Int] = [:]
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("AppleDeviceManagementHIDEventService")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else { return [:] }
        defer { IOObjectRelease(iterator) }
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            if let percent = property("BatteryPercent") as? Int, let address = property("DeviceAddress") as? String {
                result[address.lowercased().replacingOccurrences(of: ":", with: "-")] = percent
            }
        }
        return result
    }

    private static let airPodsModels: [Int: DeviceKind] = [
        0x2002: .airpods, 0x200F: .airpods, 0x2013: .airpods, 0x2019: .airpods, 0x201B: .airpods,
        0x200E: .airpodsPro, 0x2014: .airpodsPro, 0x2024: .airpodsPro, 0x2027: .airpodsPro,
        0x200A: .airpodsMax, 0x201F: .airpodsMax,
    ]

    static func kind(name: String, vendor: Int = 0, product: Int = 0, major: BluetoothDeviceClassMajor = 0) -> DeviceKind {
        if vendor == appleVendor, let kind = airPodsModels[product] { return kind }
        let lower = name.lowercased()
        if lower.contains("airpods max") { return .airpodsMax }
        if lower.contains("airpods pro") { return .airpodsPro }
        if lower.contains("airpods") { return .airpods }
        if lower.contains("iphone") { return .iphone }
        if lower.contains("ipad") { return .ipad }
        if lower.contains("watch") { return .watch }
        if lower.contains("keyboard") || lower.contains("keys") { return .keyboard }
        if lower.contains("trackpad") { return .trackpad }
        if lower.contains("mouse") || lower.contains("mx master") { return .mouse }
        if lower.contains("controller") { return .gamepad }
        if major == BluetoothDeviceClassMajor(kBluetoothDeviceClassMajorAudio) { return .headphones }
        return .other
    }
}
