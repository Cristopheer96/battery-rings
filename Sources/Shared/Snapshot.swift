import Foundation

// Lo que la app le deja al widget: un nivel ya resumido por dispositivo
struct SnapshotDevice: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var symbol: String
    var percent: Int
    var charging: Bool
    // Solo AirPods: cada auricular y el estuche
    var detail: String?
}

enum SharedSnapshot {
    // Sale del Info.plist porque empieza con el equipo de quien compila
    static let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String ?? ""

    private static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("devices.json")
    }

    static func load() -> [SnapshotDevice] {
        guard let file, let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([SnapshotDevice].self, from: data)) ?? []
    }

    // Devuelve true solo si cambió algo, para no recargar el widget de más
    static func save(_ devices: [SnapshotDevice]) -> Bool {
        guard let file, devices != load(), let data = try? JSONEncoder().encode(devices) else { return false }
        return (try? data.write(to: file, options: .atomic)) != nil
    }
}
