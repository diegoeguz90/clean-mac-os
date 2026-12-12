import SwiftUI
import AppKit
import CleanMacCore

struct ContentView: View {
    @Bindable var viewModel: MainViewModel

    var body: some View {
        NavigationSplitView {
            List(SidebarSection.allCases, selection: $viewModel.selectedSection) { section in
                NavigationLink(value: section) {
                    HStack {
                        Label(section.rawValue, systemImage: section.sfSymbol)
                        Spacer()
                        if section == .results && viewModel.totalSelectedBytes > 0 {
                            Text(ByteCountFormatter.string(fromByteCount: viewModel.totalSelectedBytes, countStyle: .file))
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.tint.opacity(0.15), in: Capsule())
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
            .listStyle(.sidebar)
        } detail: {
            VStack(spacing: 0) {
                if let banner = viewModel.lastCleanBanner {
                    HStack(spacing: 10) {
                        Image(systemName: viewModel.lastErrorNeedsPermission ? "exclamationmark.shield.fill" : "checkmark.circle.fill")
                            .foregroundStyle(viewModel.lastErrorNeedsPermission ? .orange : .green)
                        Text(banner)
                            .font(.callout)
                        Spacer()
                        if viewModel.lastErrorNeedsPermission {
                            Button("Obtener Permiso") {
                                viewModel.openFullDiskAccessSettings()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        Button("Cerrar") {
                            viewModel.lastCleanBanner = nil
                            viewModel.lastErrorNeedsPermission = false
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background((viewModel.lastErrorNeedsPermission ? Color.orange : Color.green).opacity(0.12))
                }

                Group {
                    switch viewModel.selectedSection {
                    case .dashboard:
                        DashboardView(viewModel: viewModel)
                    case .results:
                        ScanResultsView(viewModel: viewModel)
                    case .uninstaller:
                        UninstallerView(viewModel: viewModel)
                    case .health:
                        HealthView(viewModel: viewModel)
                    case .settings:
                        SettingsView(viewModel: viewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.isScanning {
                    ProgressView(value: viewModel.scanProgress)
                        .progressViewStyle(.linear)
                        .frame(width: 120)
                }
                Button {
                    viewModel.startScan()
                } label: {
                    Label(viewModel.isScanning ? "Escaneando..." : "Escanear Mac", systemImage: "magnifyingglass")
                }
                .disabled(viewModel.isScanning)
            }
        }
        .sheet(isPresented: $viewModel.showDryRunSheet) {
            DryRunModalView(viewModel: viewModel)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshPermissions()
            Task {
                await NotificationManager.shared.refreshAuthorizationStatus()
            }
        }
    }
}
