import SwiftUI

// Anillo de batería; sin dispositivo dibuja solo el aro vacío
struct BatteryRing: View {
    let device: SnapshotDevice?
    let size: CGFloat

    private var lineWidth: CGFloat { size * 0.12 }
    private var stroke: StrokeStyle { StrokeStyle(lineWidth: lineWidth, lineCap: .round) }
    // Hueco arriba para el rayo mientras carga
    private var gap: CGFloat { device?.charging == true ? 0.07 : 0 }
    private var color: Color { (device?.percent ?? 100) <= 20 ? .red : .green }

    var body: some View {
        ZStack {
            arc(to: 1).stroke(Color.gray.opacity(0.3), style: stroke)
            if let device {
                arc(to: CGFloat(min(max(device.percent, 0), 100)) / 100).stroke(color, style: stroke)
                Image(systemName: device.symbol)
                    .font(.system(size: size * 0.36))
                if device.charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: lineWidth * 1.7))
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

// Mediano: cuatro anillos con su porcentaje
struct RingsRow: View {
    let devices: [SnapshotDevice]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<4, id: \.self) { index in
                let device = slot(index, in: devices)
                VStack(spacing: 10) {
                    BatteryRing(device: device, size: 54)
                    Text(device.map { "\($0.percent)%" } ?? " ")
                        .font(.system(size: 15))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// Pequeño: cuatro anillos en cuadrícula
struct RingsGrid: View {
    let devices: [SnapshotDevice]

    var body: some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 14) {
            ForEach(0..<2, id: \.self) { row in
                GridRow {
                    ForEach(0..<2, id: \.self) { column in
                        BatteryRing(device: slot(row * 2 + column, in: devices), size: 50)
                    }
                }
            }
        }
    }
}

// Pequeño: un dispositivo con el porcentaje en grande
struct SingleDevice: View {
    let device: SnapshotDevice?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BatteryRing(device: device, size: 58)
            Spacer(minLength: 0)
            Text(device.map { "\($0.percent)%" } ?? "—")
                .font(.system(size: 34))
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
