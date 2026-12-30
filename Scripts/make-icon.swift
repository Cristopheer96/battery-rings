// Dibuja el icono de la app en todos sus tamaños.
// Uso: swift Scripts/make-icon.swift Sources/App/Assets.xcassets/AppIcon.appiconset
import AppKit
import SwiftUI

// Rayo propio: los SF Symbols no se pueden usar en iconos de app
struct Bolt: Shape {
    func path(in rect: CGRect) -> Path {
        let points: [(CGFloat, CGFloat)] = [(0.62, 0.00), (0.12, 0.58), (0.46, 0.58), (0.38, 1.00), (0.88, 0.42), (0.54, 0.42)]
        var path = Path()
        for (index, point) in points.enumerated() {
            let p = CGPoint(x: rect.minX + point.0 * rect.width, y: rect.minY + point.1 * rect.height)
            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

struct Icon: View {
    private let green = Color(red: 0.19, green: 0.82, blue: 0.35)
    private let lime = Color(red: 0.78, green: 0.96, blue: 0.44)
    private let ring: CGFloat = 492
    private let line: CGFloat = 90

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 185.4, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(
                colors: [Color(red: 0.14, green: 0.18, blue: 0.17), Color(red: 0.03, green: 0.05, blue: 0.05)],
                startPoint: .top, endPoint: .bottom))
            RadialGradient(colors: [green.opacity(0.30), .clear], center: .center, startRadius: 0, endRadius: 430)
                .clipShape(shape)

            Circle().stroke(Color.white.opacity(0.09), lineWidth: line)
                .frame(width: ring, height: ring)
            // El degradado arranca antes de 0° para que la punta redonda no tome el color final
            Circle().trim(from: 0, to: 0.76)
                .stroke(
                    AngularGradient(
                        stops: [.init(color: green, location: 0.04), .init(color: lime, location: 0.79)],
                        center: .center, startAngle: .degrees(-12), endAngle: .degrees(348)),
                    style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: ring, height: ring)
                .shadow(color: green.opacity(0.55), radius: 30)

            Bolt()
                .fill(.white)
                .overlay(Bolt().stroke(.white, style: StrokeStyle(lineWidth: 20, lineJoin: .round)))
                .frame(width: 176, height: 266)
                // Sin agrupar, la sombra del borde cae sobre el relleno
                .compositingGroup()
                .shadow(color: .black.opacity(0.35), radius: 14, y: 8)

            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.02)], startPoint: .top, endPoint: .bottom),
                lineWidth: 3)
        }
        .frame(width: 824, height: 824)
        .shadow(color: .black.opacity(0.30), radius: 18, y: 10)
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: Icon())
            renderer.scale = CGFloat(size * scale) / 1024
            let rep = NSBitmapImageRep(cgImage: renderer.cgImage!)
            let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
            try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
        }
    }
}
