import Foundation
import os

let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "batteryrings", category: "app")

enum DeviceKind {
    case mac, iphone, ipad, watch, airpods, airpodsPro, airpodsMax
    case keyboard, mouse, trackpad, gamepad, headphones, other

    var symbol: String {
        switch self {
        case .mac: "laptopcomputer"
        case .iphone: "iphone"
        case .ipad: "ipad"
        case .watch: "applewatch"
        case .airpods: "airpods.gen3"
        case .airpodsPro: "airpodspro"
        case .airpodsMax: "airpodsmax"
        case .keyboard: "keyboard"
        case .mouse: "computermouse"
        case .trackpad: "rectangle.and.hand.point.up.left"
        case .gamepad: "gamecontroller"
        case .headphones: "headphones"
        case .other: "dot.radiowaves.left.and.right"
        }
    }

    // Orden en la lista
    var rank: Int {
        switch self {
        case .mac: 0
        case .iphone, .ipad: 1
        case .watch: 2
        case .airpods, .airpodsPro, .airpodsMax, .headphones: 3
        default: 4
        }
    }
}

struct Level: Equatable {
    var percent: Int
    var charging = false
}

struct Device: Identifiable, Equatable {
    let id: String
    var name: String
    var kind: DeviceKind
    var main: Level?
    var left: Level?
    var right: Level?
    var caseLevel: Level?
    // Lectura por BLE: llega en pasos de 10 %
    var approximate = false
    var detail: String?
    var lastSeen = Date()

    var hasLevels: Bool { main != nil || left != nil || right != nil || caseLevel != nil }
}

extension Device {
    // Un solo nivel para el widget: en AirPods, el auricular más bajo
    var snapshot: SnapshotDevice? {
        let pods = [left, right].compactMap { $0 }
        guard let level = main ?? pods.min(by: { $0.percent < $1.percent }) ?? caseLevel else { return nil }
        let parts = [("L", left), ("R", right), ("Case", caseLevel)].compactMap { label, part in
            part.map { "\(String(localized: String.LocalizationValue(label))) \($0.percent)%" }
        }
        return SnapshotDevice(id: id, name: name, symbol: kind.symbol, percent: level.percent, charging: level.charging,
                              detail: parts.count > 1 ? parts.joined(separator: " · ") : nil)
    }
}
