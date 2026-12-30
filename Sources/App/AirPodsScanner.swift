import CoreBluetooth
import Foundation

struct AirPodsReading: Equatable {
    var model: Int
    var left: Level?
    var right: Level?
    var caseLevel: Level?
    var rssi: Int
    var peripheral: UUID
}

// Escucha los anuncios BLE de los AirPods: traen la batería aunque no estén conectados al Mac
final class AirPodsScanner: NSObject, CBCentralManagerDelegate {
    // Se llama en el hilo principal
    var onReading: ((AirPodsReading) -> Void)?

    private let queue = DispatchQueue(label: "batteryrings.ble")
    private var central: CBCentralManager!
    private var wantsScan = false
    private var stopWork: DispatchWorkItem?
    private var lastSent: [UUID: (reading: AirPodsReading, date: Date)] = [:]

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: queue)
    }

    static var denied: Bool { CBCentralManager.authorization == .denied }

    // Escanea por ventanas para no dejar el radio encendido siempre
    func scan(for seconds: TimeInterval) {
        queue.async { [self] in
            self.wantsScan = true
            self.startIfReady()
            self.stopWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.wantsScan = false
                if self.central.state == .poweredOn { self.central.stopScan() }
            }
            self.stopWork = work
            self.queue.asyncAfter(deadline: .now() + seconds, execute: work)
        }
    }

    private func startIfReady() {
        guard wantsScan, central.state == .poweredOn else { return }
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        log.info("Bluetooth estado=\(central.state.rawValue, privacy: .public)")
        startIfReady()
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard let data = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
              let reading = Self.parse(data, rssi: RSSI.intValue, peripheral: peripheral.identifier) else { return }
        // Los anuncios llegan varias veces por segundo: solo avisar si cambió o pasaron 5 s
        if let last = lastSent[reading.peripheral],
           Date().timeIntervalSince(last.date) < 5,
           last.reading.left == reading.left, last.reading.right == reading.right,
           last.reading.caseLevel == reading.caseLevel { return }
        lastSent[reading.peripheral] = (reading, Date())
        DispatchQueue.main.async { self.onReading?(reading) }
    }

    // Anuncio "proximity pairing" de Apple: 4C 00 | 07 19 | 01 | modelo(2) | estado | pods | carga+estuche | ...
    static func parse(_ data: Data, rssi: Int, peripheral: UUID) -> AirPodsReading? {
        let bytes = [UInt8](data)
        guard bytes.count >= 11, bytes[0] == 0x4C, bytes[1] == 0x00, bytes[2] == 0x07, bytes[3] == 0x19 else { return nil }
        let model = Int(bytes[5]) | Int(bytes[6]) << 8
        // Este bit indica cuál auricular va en cada nibble
        let flipped = bytes[7] & 0x20 == 0
        let high = Int(bytes[8] >> 4), low = Int(bytes[8] & 0x0F)
        let charge = bytes[9] >> 4

        // 0–10 son decenas de porcentaje; 15 es "sin dato"
        func level(_ raw: Int, charging: Bool) -> Level? {
            raw <= 10 ? Level(percent: raw * 10, charging: charging) : nil
        }
        return AirPodsReading(
            model: model,
            left: level(flipped ? high : low, charging: charge & (flipped ? 0b10 : 0b01) != 0),
            right: level(flipped ? low : high, charging: charge & (flipped ? 0b01 : 0b10) != 0),
            caseLevel: level(Int(bytes[9] & 0x0F), charging: charge & 0b100 != 0),
            rssi: rssi,
            peripheral: peripheral
        )
    }
}
