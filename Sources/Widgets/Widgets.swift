import AppIntents
import SwiftUI
import WidgetKit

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
    static func current(preview: Bool, selected: String? = nil) -> DevicesEntry {
        let devices = SharedSnapshot.load()
        if devices.isEmpty && preview { return sample }
        return DevicesEntry(devices: devices, selected: selected)
    }

    static let sample = DevicesEntry(devices: [
        SnapshotDevice(id: "1", name: "iPhone", symbol: "iphone", percent: 80, charging: false),
        SnapshotDevice(id: "2", name: "AirPods", symbol: "airpodspro", percent: 55, charging: false),
        SnapshotDevice(id: "3", name: String(localized: "Keyboard"), symbol: "keyboard", percent: 100, charging: true),
        SnapshotDevice(id: "4", name: "Mac", symbol: "laptopcomputer", percent: 18, charging: false),
    ])
}

// La app recarga los widgets cuando cambia una lectura; el plazo es solo de respaldo
private func backupTimeline(_ entry: DevicesEntry) -> Timeline<DevicesEntry> {
    Timeline(entries: [entry], policy: .after(.now + 15 * 60))
}

// MARK: - Varios dispositivos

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
        if family == .systemSmall {
            RingsGrid(devices: entry.devices)
        } else {
            RingsRow(devices: entry.devices)
        }
    }
}

struct DevicesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "devices", provider: DevicesProvider()) { entry in
            DevicesWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Devices")
        .description("Battery level of up to four devices.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Un dispositivo, a elegir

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
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("One device")
        .description("Battery level of one device, in large type.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct WidgetsBundle: WidgetBundle {
    var body: some Widget {
        DevicesWidget()
        DeviceWidget()
    }
}
