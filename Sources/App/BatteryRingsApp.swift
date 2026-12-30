import SwiftUI

@main
struct BatteryRingsApp: App {
    @State private var store = DeviceStore()

    init() { LoginItem.enableOnFirstLaunch() }

    var body: some Scene {
        MenuBarExtra("Battery Rings", systemImage: "battery.75percent") {
            PanelView().environment(store)
        }
        .menuBarExtraStyle(.window)
    }
}
