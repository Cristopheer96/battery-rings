import SwiftUI

struct PanelView: View {
    @Environment(DeviceStore.self) private var store
    @AppStorage(LowBatteryAlerts.enabledKey) private var alertsEnabled = true
    @AppStorage(LowBatteryAlerts.thresholdKey) private var alertThreshold = 20
    @State private var alertsBlocked = false
    @State private var opensAtLogin = LoginItem.isEnabled

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(verbatim: "Battery Rings").font(.headline)
                Spacer()
                Menu {
                    Toggle("Low battery alerts", isOn: $alertsEnabled)
                    Picker("Alert at", selection: $alertThreshold) {
                        ForEach(LowBatteryAlerts.thresholds, id: \.self) { Text(verbatim: "\($0)%").tag($0) }
                    }
                    if alertsBlocked {
                        Divider()
                        Button("Turn on notifications in System Settings…") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                        }
                    }
                } label: {
                    Image(systemName: alertsEnabled && !alertsBlocked ? "bell" : "bell.slash")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Low battery alerts")
                Button {
                    store.refresh(scanSeconds: 30)
                } label: {
                    if store.refreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.borderless)
                .help("Refresh")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 6)
            // Se vuelve a consultar al refrescar, por si el permiso cambió en Ajustes
            .task(id: store.lastRefresh) { alertsBlocked = await LowBatteryAlerts.blocked() }

            if store.devices.isEmpty {
                Text(store.refreshing ? LocalizedStringKey("Looking for devices…") : LocalizedStringKey("No devices yet"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ForEach(store.devices) { DeviceRow(device: $0) }
            }

            if AirPodsScanner.denied {
                Text("No Bluetooth permission: turn it on in System Settings › Privacy & Security › Bluetooth.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }

            Divider().padding(.top, 6)
            HStack {
                if let date = store.lastRefresh {
                    Text("Updated \(date.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { enabled in
                    LoginItem.set(enabled)
                    // Se lee de vuelta: macOS puede no haberlo aceptado
                    opensAtLogin = LoginItem.isEnabled
                }))
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .font(.caption)
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .frame(width: 330)
        // Al abrir el panel: lectura fresca y escaneo más largo
        .onAppear {
            store.refresh(scanSeconds: 30)
            opensAtLogin = LoginItem.isEnabled
        }
    }
}

struct DeviceRow: View {
    let device: Device

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: device.kind.symbol)
                .font(.system(size: 17))
                .frame(width: 34, height: 34)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 1) {
                Text(device.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if let main = device.main {
                BatteryGlyph(level: main)
            } else {
                HStack(spacing: 10) {
                    if let left = device.left { PartLevel(label: "L", level: left) }
                    if let right = device.right { PartLevel(label: "R", level: right) }
                    if let caseLevel = device.caseLevel { PartLevel(label: "Case", level: caseLevel) }
                }
                // Los porcentajes no se parten: se recorta el nombre
                .fixedSize()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private var subtitle: String? {
        let minutes = Int(Date().timeIntervalSince(device.lastSeen) / 60)
        let age = minutes >= 2 ? String(localized: "\(minutes) min ago") : nil
        let parts = [device.detail, age].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private func levelColor(_ level: Level) -> Color {
    if level.percent <= 20 { return .red }
    return level.charging ? .green : .primary
}

struct BatteryGlyph: View {
    let level: Level

    var body: some View {
        HStack(spacing: 5) {
            if level.charging {
                Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundStyle(.green)
            }
            Text("\(level.percent)%")
                .font(.system(size: 13, weight: .medium))
                .monospacedDigit()
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3.5)
                    .stroke(.secondary.opacity(0.6), lineWidth: 1)
                    .frame(width: 26, height: 12)
                RoundedRectangle(cornerRadius: 2)
                    .fill(levelColor(level))
                    .frame(width: max(2, 22 * CGFloat(level.percent) / 100), height: 8)
                    .padding(.leading, 2)
            }
        }
    }
}

struct PartLevel: View {
    let label: LocalizedStringKey
    let level: Level

    var body: some View {
        VStack(spacing: 1) {
            Text(label).font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
            HStack(spacing: 2) {
                if level.charging {
                    Image(systemName: "bolt.fill").font(.system(size: 8)).foregroundStyle(.green)
                }
                Text("\(level.percent)%")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(level.percent <= 20 ? .red : .primary)
            }
        }
    }
}
