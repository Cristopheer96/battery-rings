import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class DeviceStore {
    private(set) var devices: [Device] = []
    private(set) var lastRefresh: Date?
    private(set) var refreshing = false

    @ObservationIgnored private var known: [String: Device] = [:]
    @ObservationIgnored private var paired: [PairedDevice] = []
    // Por modelo de AirPods: qué periférico BLE estamos siguiendo
    @ObservationIgnored private var tracked: [Int: (peripheral: UUID, rssi: Int, date: Date)] = [:]
    @ObservationIgnored private let scanner = AirPodsScanner()
    @ObservationIgnored private let work = DispatchQueue(label: "batteryrings.refresh")
    @ObservationIgnored private var timer: Timer?

    init() {
        scanner.onReading = { [weak self] reading in
            MainActor.assumeIsolated { self?.apply(reading) }
        }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh(scanSeconds: TimeInterval = 10) {
        scanner.scan(for: scanSeconds)
        guard !refreshing else { return }
        refreshing = true

        paired = BluetoothDevices.read()
        var fresh = paired.compactMap(\.device)
        if let mac = MacBattery.read() { fresh.append(mac) }
        log.info("enlazados=\(self.paired.map { "\($0.name) \(String($0.vendorID, radix: 16)):\(String($0.productID, radix: 16)) con=\($0.connected)" }.joined(separator: " | "), privacy: .public)")

        work.async {
            let mobile = MobileDevices.read()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    for device in fresh + mobile { self.known[device.id] = device }
                    self.lastRefresh = Date()
                    self.refreshing = false
                    self.publish()
                }
            }
        }
    }

    private func apply(_ reading: AirPodsReading) {
        // Solo AirPods del mismo modelo que alguno enlazado a este Mac
        guard reading.rssi > -80,
              let owner = paired.first(where: { $0.vendorID == BluetoothDevices.appleVendor && $0.productID == reading.model })
        else { return }
        // La lectura exacta del Mac manda mientras estén conectados
        if owner.device != nil { return }

        // Si hay varios del mismo modelo cerca, seguir al de señal más fuerte
        if let current = tracked[reading.model], current.peripheral != reading.peripheral,
           Date().timeIntervalSince(current.date) < 15, current.rssi >= reading.rssi { return }
        tracked[reading.model] = (reading.peripheral, reading.rssi, Date())

        var device = Device(id: owner.id, name: owner.name, kind: owner.kind)
        if owner.kind == .airpodsMax {
            device.main = reading.left ?? reading.right
        } else {
            device.left = reading.left
            device.right = reading.right
            device.caseLevel = reading.caseLevel ?? known[owner.id]?.caseLevel
        }
        guard device.hasLevels else { return }
        device.approximate = true
        device.detail = String(localized: "Nearby · approx.")
        if known[owner.id].map({ $0.left != device.left || $0.right != device.right || $0.main != device.main }) ?? true {
            log.info("airpods \(owner.name, privacy: .public) L=\(device.left?.percent ?? -1) R=\(device.right?.percent ?? -1) E=\(device.caseLevel?.percent ?? -1) U=\(device.main?.percent ?? -1) rssi=\(reading.rssi)")
        }
        known[owner.id] = device
        publish()
    }

    private func publish() {
        // Lo que lleva 30 min sin verse sale de la lista
        known = known.filter { Date().timeIntervalSince($0.value.lastSeen) < 30 * 60 }
        devices = known.values.sorted {
            ($0.kind.rank, $0.name) < ($1.kind.rank, $1.name)
        }

        // En el widget el Mac va al final: su batería ya está en la barra de menú
        let others = devices.filter { $0.kind != .mac }, macs = devices.filter { $0.kind == .mac }
        let snapshot = (others + macs).compactMap(\.snapshot)
        if SharedSnapshot.save(snapshot) {
            log.info("widget=\(snapshot.map { "\($0.name) \($0.percent)%\($0.charging ? " cargando" : "")" }.joined(separator: " | "), privacy: .public)")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
