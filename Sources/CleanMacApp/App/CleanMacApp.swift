import SwiftUI
import AppKit

@main
struct CleanMacApp: App {
    @State private var viewModel = MainViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 920, minHeight: 620)
        }
        .windowStyle(.titleBar)

        Settings {
            SettingsView(viewModel: viewModel)
                .frame(width: 560, height: 500)
        }
    }
}
