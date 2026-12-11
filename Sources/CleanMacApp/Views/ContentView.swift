import SwiftUI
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
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(banner)
                            .font(.callout)
                        Spacer()
                        Button("Cerrar") {
                            viewModel.lastCleanBanner = nil
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.green.opacity(0.1))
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
    }
}
