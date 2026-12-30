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
    // El Mac no dice si los AirPods conectados están cargando; eso sale del anuncio BLE
    @ObservationIgnored private var chargeFlags: [String: (left: Bool, right: Bool, caseCharging: Bool, date: Date)] = [:]
    @ObservationIgnored private let scanner = AirPodsScanner()
    @ObservationIgnored private let accessories = AccessoryBatteries()
    // Lecturas por GATT: ceden ante otra fuente que traiga el mismo dispositivo
    @ObservationIgnored private var gattIDs: Set<String> = []
    @ObservationIgnored private let alerts = LowBatteryAlerts()
    @ObservationIgnored private let started = Date()
    @ObservationIgnored private let work = DispatchQueue(label: "batteryrings.refresh")
    @ObservationIgnored private var timer: Timer?

    init() {
        scanner.onReading = { [weak self] reading in
            MainActor.assumeIsolated { self?.apply(reading) }
        }
        accessories.onReading = { [weak self] id, name, percent in
            MainActor.assumeIsolated { self?.apply(accessory: id, name: name, percent: percent) }
        }
        alerts.requestPermission()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh(scanSeconds: TimeInterval = 10) {
        scanner.scan(for: scanSeconds)
        accessories.refresh()
        guard !refreshing else { return }
        refreshing = true

        paired = BluetoothDevices.read()
        var fresh = paired.compactMap(\.device).map(withCharge)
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

        // Si hay varios del mismo modelo cerca, seguir al de señal más fuerte
        if let current = tracked[reading.model], current.peripheral != reading.peripheral,
           Date().timeIntervalSince(current.date) < 15, current.rssi >= reading.rssi { return }
        tracked[reading.model] = (reading.peripheral, reading.rssi, Date())
        chargeFlags[owner.id] = (reading.left?.charging ?? false, reading.right?.charging ?? false,
                                 reading.caseLevel?.charging ?? false, Date())

        // Conectados: el porcentaje exacto lo da el Mac y del anuncio solo se toma la carga
        if owner.device != nil {
            if let exact = known[owner.id], withCharge(exact) != exact {
                known[owner.id] = withCharge(exact)
                publish()
            }
            return
        }

        var device = Device(id: owner.id, name: owner.name, kind: owner.kind)
        if owner.kind == .airpodsMax {
            // Un solo nivel: llega en una mitad del byte y la otra viene en 0
            device.main = [reading.left, reading.right].compactMap { $0 }.max { $0.percent < $1.percent }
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

    private func apply(accessory id: String, name: String, percent: Int) {
        let owner = paired.first { $0.name == name && $0.connected }
        // Si el Mac ya da la batería de ese accesorio, su lectura manda
        if owner?.device != nil { return }
        let device = Device(id: owner?.id ?? id, name: name, kind: owner?.kind ?? BluetoothDevices.kind(name: name),
                            main: Level(percent: percent))
        if known[device.id]?.main != device.main {
            log.info("gatt \(name, privacy: .public) \(percent)%")
        }
        gattIDs.insert(device.id)
        known[device.id] = device
        publish()
    }

    private func withCharge(_ device: Device) -> Device {
        guard let flags = chargeFlags[device.id], Date().timeIntervalSince(flags.date) < 180 else { return device }
        var device = device
        device.main?.charging = flags.left || flags.right
        device.left?.charging = flags.left
        device.right?.charging = flags.right
        device.caseLevel?.charging = flags.caseCharging
        return device
    }

    private func publish() {
        // Lo que lleva 30 min sin verse sale de la lista
        known = known.filter { Date().timeIntervalSince($0.value.lastSeen) < 30 * 60 }
        // Un iPhone cercano también contesta por GATT: se queda la lectura de la otra fuente
        let named = Set(known.values.filter { !gattIDs.contains($0.id) }.map(\.name))
        devices = known.values.filter { !(gattIDs.contains($0.id) && named.contains($0.name)) }.sorted {
            ($0.kind.rank, $0.name) < ($1.kind.rank, $1.name)
        }
        // Recién abierta aún no se sabe si los AirPods conectados están cargando
        if Date().timeIntervalSince(started) > 15 { alerts.check(devices) }

        // El Mac va primero; el resto del orden lo puede cambiar cada widget
        let snapshot = devices.flatMap(\.snapshots)
        if SharedSnapshot.save(snapshot) {
            log.info("widget=\(snapshot.map { "\($0.name) \($0.percent)%\($0.charging ? " cargando" : "")" }.joined(separator: " | "), privacy: .public)")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
