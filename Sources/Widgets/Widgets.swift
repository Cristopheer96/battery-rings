import AppIntents
import SwiftUI
import WidgetKit
import WidgetKitSPI

struct DevicesEntry: TimelineEntry {
    let date = Date()
    let devices: [SnapshotDevice]
    // Solo lo usa el widget de un dispositivo
    var selected: String?

    var single: SnapshotDevice? {
        guard let selected else { return devices.first }
        return devices.first { $0.id == selected }
    }

    // En la galería de widgets, si aún no hay lecturas, se enseña una muestra
    static func current(preview: Bool, selected: String? = nil, chosen: [DeviceEntity]? = nil) -> DevicesEntry {
        var devices = SharedSnapshot.load()
        if devices.isEmpty && preview { return sample }
        // Con dispositivos elegidos salen solo esos, en su orden; sin elegir, todos
        if let chosen, !chosen.isEmpty {
            devices = chosen.compactMap { entity in devices.first { $0.id == entity.id } }
        }
        return DevicesEntry(devices: devices, selected: selected)
    }

    static let sample = DevicesEntry(devices: [
        SnapshotDevice(id: "1", name: "iPhone", symbol: "iphone", percent: 80, charging: false),
        SnapshotDevice(id: "2", name: "AirPods", symbol: "airpodspro", percent: 55, charging: false, detail: "L 55% · R 60%"),
        SnapshotDevice(id: "3", name: String(localized: "Keyboard"), symbol: "keyboard", percent: 100, charging: true),
        SnapshotDevice(id: "4", name: "Mac", symbol: "laptopcomputer", percent: 18, charging: false),
        SnapshotDevice(id: "5", name: "AirPods Max", symbol: "airpodsmax", percent: 64, charging: false),
        SnapshotDevice(id: "6", name: "iPad", symbol: "ipad", percent: 92, charging: false),
    ])
}

// La app recarga los widgets cuando cambia una lectura; el plazo es solo de respaldo
private func backupTimeline(_ entry: DevicesEntry) -> Timeline<DevicesEntry> {
    Timeline(entries: [entry], policy: .after(.now + 15 * 60))
}

// MARK: - Todos los dispositivos

struct DevicesProvider: TimelineProvider {
    func placeholder(in context: Context) -> DevicesEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (DevicesEntry) -> Void) {
        completion(.current(preview: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DevicesEntry>) -> Void) {
        completion(backupTimeline(.current(preview: false)))
    }
}

struct DevicesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DevicesEntry

    var body: some View {
        switch family {
        case .systemSmall: RingsGrid(devices: entry.devices)
        case .systemLarge: DevicesList(devices: entry.devices)
        default: RingsRow(devices: entry.devices)
        }
    }
}

// Se queda sin configuración: un widget ya colocado deja de recargar si su tipo pasa a pedir intent
struct DevicesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "devices", provider: DevicesProvider()) { entry in
            DevicesWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .backgroundStyle(.blur)
        .configurationDisplayName("Devices")
        .description("Battery level of all your devices, as rings or as a list.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        // Cada diseño pone su propio margen: los anillos necesitan llegar más cerca del borde
        .contentMarginsDisabled()
    }
}

// MARK: - Dispositivos elegidos

struct SelectDevicesIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose devices"

    // Vacío = todos; el tope es lo que cabe en cada tamaño
    @Parameter(title: "Devices", size: [
        .systemSmall: IntentCollectionSize(min: 0, max: 9),
        .systemMedium: IntentCollectionSize(min: 0, max: 8),
        .systemLarge: IntentCollectionSize(min: 0, max: 8),
    ])
    var devices: [DeviceEntity]?
}

struct ChosenDevicesProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DevicesEntry { .sample }

    func snapshot(for configuration: SelectDevicesIntent, in context: Context) async -> DevicesEntry {
        .current(preview: context.isPreview, chosen: configuration.devices)
    }

    func timeline(for configuration: SelectDevicesIntent, in context: Context) async -> Timeline<DevicesEntry> {
        backupTimeline(.current(preview: false, chosen: configuration.devices))
    }
}

struct ChosenDevicesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "chosen", intent: SelectDevicesIntent.self, provider: ChosenDevicesProvider()) { entry in
            DevicesWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .backgroundStyle(.blur)
        .configurationDisplayName("Chosen devices")
        .description("Only the devices you choose, in your order. Edit the widget to pick them.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

// MARK: - Dispositivo elegible

struct DeviceEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Device"
    static let defaultQuery = DeviceQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct DeviceQuery: EntityQuery {
    // Se conserva la elección aunque el dispositivo no esté ahora en la lista
    func entities(for identifiers: [String]) async throws -> [DeviceEntity] {
        let names = Dictionary(uniqueKeysWithValues: SharedSnapshot.load().map { ($0.id, $0.name) })
        return identifiers.map { DeviceEntity(id: $0, name: names[$0] ?? String(localized: "No reading")) }
    }

    func suggestedEntities() async throws -> [DeviceEntity] {
        SharedSnapshot.load().map { DeviceEntity(id: $0.id, name: $0.name) }
    }
}

// MARK: - Un dispositivo, a elegir

struct SelectDeviceIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose device"

    @Parameter(title: "Device")
    var device: DeviceEntity?
}

struct DeviceProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DevicesEntry { .sample }

    func snapshot(for configuration: SelectDeviceIntent, in context: Context) async -> DevicesEntry {
        .current(preview: context.isPreview, selected: configuration.device?.id)
    }

    func timeline(for configuration: SelectDeviceIntent, in context: Context) async -> Timeline<DevicesEntry> {
        backupTimeline(.current(preview: false, selected: configuration.device?.id))
    }
}

struct DeviceWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "device", intent: SelectDeviceIntent.self, provider: DeviceProvider()) { entry in
            SingleDevice(device: entry.single)
                .containerBackground(.clear, for: .widget)
        }
        .backgroundStyle(.blur)
        .configurationDisplayName("One device")
        .description("Battery level of one device, in large type.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct WidgetsBundle: WidgetBundle {
    var body: some Widget {
        DevicesWidget()
        ChosenDevicesWidget()
        DeviceWidget()
    }
}
