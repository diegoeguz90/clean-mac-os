import SwiftUI
import AppKit
import CleanMacCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?
    var openMainWindowAction: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        NotificationManager.shared.configure()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            reopenMainWindow()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        return true
    }

    func reopenMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let existing = NSApp.windows.first(where: {
            $0.isVisible == false && $0.canBecomeMain && !($0 is NSPanel) && $0.title == "CleanMac"
        }) {
            existing.makeKeyAndOrderFront(nil)
            return
        }
        if let visible = NSApp.windows.first(where: {
            $0.isVisible && $0.canBecomeMain && !($0 is NSPanel)
        }) {
            visible.makeKeyAndOrderFront(nil)
            return
        }
        openMainWindowAction?()
    }
}

@main
struct CleanMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var viewModel = MainViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        Window("CleanMac", id: "main") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 820, minHeight: 560)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1040, height: 700)

        MenuBarExtra("CleanMac", systemImage: "sparkles", isInserted: $viewModel.showMenuBarExtra) {
            MenuBarView(viewModel: viewModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(viewModel: viewModel)
                .frame(minWidth: 520, idealWidth: 580, minHeight: 460, idealHeight: 540)
        }
    }
}
