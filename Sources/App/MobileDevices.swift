import Foundation

// iPhone/iPad de confianza (USB o Wi‑Fi) leídos con el framework privado MobileDevice.
// Las llamadas bloquean por red: usar fuera del hilo principal.
enum MobileDevices {
    private typealias Dev = UnsafeRawPointer
    private typealias ListFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias StatusFn = @convention(c) (Dev) -> Int32
    private typealias IdentifierFn = @convention(c) (Dev) -> Unmanaged<CFString>?
    private typealias ValueFn = @convention(c) (Dev, CFString?, CFString?) -> Unmanaged<CFTypeRef>?

    private struct API {
        let list: ListFn
        let connect, disconnect, validate, start, stop, interface: StatusFn
        let identifier: IdentifierFn
        let value: ValueFn

        init?() {
            guard let handle = dlopen("/System/Library/PrivateFrameworks/MobileDevice.framework/MobileDevice", RTLD_NOW) else { return nil }
            func sym<T>(_ name: String) -> T? { dlsym(handle, name).map { unsafeBitCast($0, to: T.self) } }
            guard let list: ListFn = sym("AMDCreateDeviceList"),
                  let connect: StatusFn = sym("AMDeviceConnect"),
                  let disconnect: StatusFn = sym("AMDeviceDisconnect"),
                  let validate: StatusFn = sym("AMDeviceValidatePairing"),
                  let start: StatusFn = sym("AMDeviceStartSession"),
                  let stop: StatusFn = sym("AMDeviceStopSession"),
                  let interface: StatusFn = sym("AMDeviceGetInterfaceType"),
                  let identifier: IdentifierFn = sym("AMDeviceCopyDeviceIdentifier"),
                  let value: ValueFn = sym("AMDeviceCopyValue") else { return nil }
            self.list = list
            self.connect = connect
            self.disconnect = disconnect
            self.validate = validate
            self.start = start
            self.stop = stop
            self.interface = interface
            self.identifier = identifier
            self.value = value
        }
    }

    private static let api = API()

    static func read() -> [Device] {
        guard let api, let list = api.list()?.takeRetainedValue() else { return [] }
        var found: [String: Device] = [:]
        for index in 0..<CFArrayGetCount(list) {
            guard let dev = CFArrayGetValueAtIndex(list, index) else { continue }
            let udid = api.identifier(dev)?.takeRetainedValue() as String? ?? ""
            let usb = api.interface(dev) == 1
            // El mismo equipo puede venir por USB y por Wi‑Fi: gana USB
            if udid.isEmpty || (found[udid] != nil && !usb) { continue }

            guard api.connect(dev) == 0 else { continue }
            defer { _ = api.disconnect(dev) }
            guard api.validate(dev) == 0, api.start(dev) == 0 else { continue }
            defer { _ = api.stop(dev) }

            func string(_ key: String) -> String? {
                api.value(dev, nil, key as CFString)?.takeRetainedValue() as? String
            }
            guard let battery = api.value(dev, "com.apple.mobile.battery" as CFString, nil)?.takeRetainedValue() as? [String: Any],
                  let percent = battery["BatteryCurrentCapacity"] as? Int else { continue }

            let kind: DeviceKind = switch string("DeviceClass") {
            case "iPad": .ipad
            case "Watch": .watch
            default: .iphone
            }
            found[udid] = Device(
                id: udid,
                name: string("DeviceName") ?? "iPhone",
                kind: kind,
                main: Level(percent: percent, charging: battery["BatteryIsCharging"] as? Bool ?? false),
                detail: usb ? "USB" : "Wi‑Fi"
            )
        }
        return Array(found.values)
    }
}
