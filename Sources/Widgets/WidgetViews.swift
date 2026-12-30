import SwiftUI

// Anillo de batería; sin dispositivo dibuja solo el aro vacío
struct BatteryRing: View {
    let device: SnapshotDevice?
    let size: CGFloat

    private var lineWidth: CGFloat { size * 0.12 }
    private var stroke: StrokeStyle { StrokeStyle(lineWidth: lineWidth, lineCap: .round) }
    // Hueco arriba para el rayo mientras carga
    private var gap: CGFloat { device?.charging == true ? 0.075 : 0 }
    private var color: Color { (device?.percent ?? 100) <= 20 ? .red : .green }

    var body: some View {
        ZStack {
            arc(to: 1).stroke(Color.gray.opacity(0.3), style: stroke)
            if let device {
                arc(to: CGFloat(min(max(device.percent, 0), 100)) / 100).stroke(color, style: stroke)
                Image(systemName: device.symbol)
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: size * 0.37, weight: .medium))
                if device.charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: lineWidth * 2))
                        .foregroundStyle(color)
                        .offset(y: -(size - lineWidth) / 2)
                }
            }
        }
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
    }

    private func arc(to fraction: CGFloat) -> some Shape {
        Circle().trim(from: gap, to: gap + (1 - 2 * gap) * fraction).rotation(.degrees(-90))
    }
}

private func slot(_ index: Int, in devices: [SnapshotDevice]) -> SnapshotDevice? {
    index < devices.count ? devices[index] : nil
}

// Mediano: una fila de 4 a 6 anillos con su porcentaje; con más, dos filas de 4
struct RingsRow: View {
    let devices: [SnapshotDevice]

    var body: some View {
        let rows = devices.count > 6 ? 2 : 1
        let columns = rows == 2 ? 4 : max(devices.count, 4)
        GeometryReader { proxy in
            // Los anillos se achican para que quepan todos
            let fit = rows == 2 ? proxy.size.height / 2 - 34 : (proxy.size.width - 28) / CGFloat(columns) - 8
            let size = min(64, fit)
            VStack(spacing: 10) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<columns, id: \.self) { column in
                            let device = slot(row * columns + column, in: devices)
                            VStack(spacing: size > 50 ? 9 : 5) {
                                BatteryRing(device: device, size: size)
                                Text(device.map { "\($0.percent)%" } ?? " ")
                                    .font(.system(size: min(15, max(12, size * 0.26)), weight: .medium))
                                    .monospacedDigit()
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// Pequeño: cuadrícula de 2×2; con más de cuatro dispositivos, de 3 columnas y hasta 9
struct RingsGrid: View {
    let devices: [SnapshotDevice]

    var body: some View {
        let columns = devices.count > 4 ? 3 : 2
        let rows = devices.count > 6 ? 3 : 2
        let spacing: CGFloat = columns == 2 ? 10 : 8
        GeometryReader { proxy in
            let size = (min(proxy.size.width, proxy.size.height) - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            Grid(horizontalSpacing: spacing, verticalSpacing: rows < columns ? 16 : spacing) {
                ForEach(0..<rows, id: \.self) { row in
                    GridRow {
                        ForEach(0..<columns, id: \.self) { column in
                            BatteryRing(device: slot(row * columns + column, in: devices), size: size)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(10)
    }
}

// Grande: lista con nombre, porcentaje y pila
struct DevicesList: View {
    let devices: [SnapshotDevice]
    // De 6 a 8 filas, según cuántos dispositivos haya
    private var rows: Int { min(max(devices.count, 6), 8) }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { index in
                if index > 0, index < devices.count { Divider() }
                Group {
                    if let device = slot(index, in: devices) { row(device) } else { Color.clear }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func row(_ device: SnapshotDevice) -> some View {
        HStack(spacing: 10) {
            Image(systemName: device.symbol)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(device.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                if let detail = device.detail {
                    Text(detail)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Text("\(device.percent)%")
                .font(.system(size: 13, weight: .medium))
                .monospacedDigit()
            BatteryBar(device: device)
        }
    }
}

// Pila pequeña de la lista, con rayo mientras carga
struct BatteryBar: View {
    let device: SnapshotDevice

    var body: some View {
        let fraction = CGFloat(min(max(device.percent, 0), 100)) / 100
        HStack(spacing: 1.5) {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.7), lineWidth: 1)
                .frame(width: 25, height: 12)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(device.percent <= 20 ? Color.red : Color.green)
                        .frame(width: max(3, 21 * fraction), height: 8)
                        .padding(.leading, 2)
                }
                .overlay {
                    if device.charging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.6), radius: 0.6)
                    }
                }
            Capsule()
                .fill(Color.secondary.opacity(0.7))
                .frame(width: 1.5, height: 4.5)
        }
    }
}

// Pequeño: un dispositivo con el porcentaje en grande
struct SingleDevice: View {
    let device: SnapshotDevice?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BatteryRing(device: device, size: 62)
            Spacer(minLength: 0)
            if let device {
                Text(device.name)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(device.map { "\($0.percent)%" } ?? "—")
                .font(.system(size: 32, weight: .medium))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
