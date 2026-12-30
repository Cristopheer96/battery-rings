import CoreBluetooth
import Foundation

// Teclados y ratones Bluetooth LE de terceros: el Mac no publica su batería, pero ellos sí, por el servicio GATT estándar
final class AccessoryBatteries: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    // Se llama en el hilo principal
    var onReading: ((_ id: String, _ name: String, _ percent: Int) -> Void)?

    private static let service = CBUUID(string: "180F")
    private static let level = CBUUID(string: "2A19")
    private let queue = DispatchQueue(label: "batteryrings.gatt")
    private var central: CBCentralManager!
    // Core Bluetooth exige retener los periféricos mientras se usan
    private var peripherals: [UUID: CBPeripheral] = [:]

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: queue)
    }

    func refresh() {
        queue.async { [self] in
            guard central.state == .poweredOn else { return }
            // Solo los que ya están conectados al Mac: no empareja nada nuevo
            for peripheral in central.retrieveConnectedPeripherals(withServices: [Self.service]) {
                peripherals[peripheral.identifier] = peripheral
                peripheral.delegate = self
                if peripheral.state == .connected { read(peripheral) } else { central.connect(peripheral) }
            }
        }
    }

    private func read(_ peripheral: CBPeripheral) {
        let known = peripheral.services?.first { $0.uuid == Self.service }?
            .characteristics?.first { $0.uuid == Self.level }
        if let known {
            peripheral.readValue(for: known)
        } else {
            peripheral.discoverServices([Self.service])
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) { refresh() }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) { read(peripheral) }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        peripherals[peripheral.identifier] = nil
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == Self.service {
            peripheral.discoverCharacteristics([Self.level], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] where characteristic.uuid == Self.level {
            peripheral.readValue(for: characteristic)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let percent = characteristic.value?.first, percent <= 100, let name = peripheral.name else { return }
        let id = peripheral.identifier.uuidString
        DispatchQueue.main.async { self.onReading?(id, name, Int(percent)) }
    }
}
