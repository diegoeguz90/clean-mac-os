import SwiftUI
import AppKit
import CleanMacCore

struct ContentView: View {
    @Bindable var viewModel: MainViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 205, ideal: 225, max: 260)
        } detail: {
            ZStack(alignment: .top) {
                detailAmbientBackground

                Group {
                    switch viewModel.selectedSection {
                    case .dashboard:
                        DashboardView(viewModel: viewModel)
                    case .spaceLens:
                        SpaceLensView(viewModel: viewModel)
                    case .uninstaller:
                        UninstallerView(viewModel: viewModel)
                    case .health:
                        HealthView(viewModel: viewModel)
                    case .settings:
                        SettingsView(viewModel: viewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let banner = viewModel.lastCleanBanner {
                    floatingStatusBanner(banner)
                        .padding(.top, 14)
                        .padding(.horizontal, 20)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.82), value: viewModel.lastCleanBanner)
        }
        .sheet(isPresented: $viewModel.showDryRunSheet) {
            DryRunModalView(viewModel: viewModel)
        }
        .onAppear {
            AppDelegate.shared?.openMainWindowAction = { [openWindow] in
                openWindow(id: "main")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshPermissions()
            Task {
                await NotificationManager.shared.refreshAuthorizationStatus()
            }
        }
    }

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            // Minimalist App Brand Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(CleanMacTheme.smartCareGradient)
                        .frame(width: 30, height: 30)
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("CleanMac")
                        .font(.headline.weight(.bold))
                    Text("macOS Care")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)

            List(SidebarSection.allCases, selection: $viewModel.selectedSection) { section in
                NavigationLink(value: section) {
                    HStack(spacing: 10) {
                        Image(systemName: section.sfSymbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(
                                viewModel.selectedSection == section
                                    ? Color.accentColor
                                    : Color.secondary
                            )
                            .frame(width: 22)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(section.rawValue)
                                .font(.body.weight(viewModel.selectedSection == section ? .semibold : .regular))
                            Text(section.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if section == .dashboard && viewModel.isScanning {
                            ProgressView()
                                .controlSize(.small)
                        } else if section == .dashboard && viewModel.totalSelectedBytes > 0 {
                            Text(ByteCountFormatter.string(fromByteCount: viewModel.totalSelectedBytes, countStyle: .file))
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.16), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        } else if section == .spaceLens && viewModel.isScanningSpaceLens {
                            ProgressView()
                                .controlSize(.small)
                        } else if section == .uninstaller && (viewModel.isUninstalling || viewModel.isInspectingApp) {
                            ProgressView()
                                .controlSize(.small)
                        } else if section == .health && viewModel.isRunningMaintenance {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .listStyle(.sidebar)

            // Compact disk health footer inside sidebar
            if let disk = viewModel.diskSpace {
                VStack(alignment: .leading, spacing: 6) {
                    Divider()
                    HStack {
                        Image(systemName: "internaldrive.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(disk.volumeName)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int(disk.usedFraction * 100))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.08))
                            Capsule()
                                .fill(disk.usedFraction > 0.85 ? CleanMacTheme.dangerGradient : CleanMacTheme.primaryGradient)
                                .frame(width: max(6, geo.size.width * disk.usedFraction))
                        }
                    }
                    .frame(height: 5)
                    Text("\(ByteCountFormatter.string(fromByteCount: disk.availableBytes, countStyle: .file)) disponibles")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
    }

    @ViewBuilder
    private var detailAmbientBackground: some View {
        switch viewModel.selectedSection {
        case .dashboard:
            AmbientBackdropView(
                tint: Color(red: 0.22, green: 0.56, blue: 0.98),
                secondaryTint: Color(red: 0.82, green: 0.30, blue: 0.68)
            )
        case .spaceLens:
            AmbientBackdropView(
                tint: Color(red: 0.14, green: 0.72, blue: 0.96),
                secondaryTint: Color(red: 0.16, green: 0.78, blue: 0.58)
            )
        case .uninstaller:
            AmbientBackdropView(
                tint: Color(red: 0.92, green: 0.34, blue: 0.52),
                secondaryTint: Color(red: 0.48, green: 0.36, blue: 0.96)
            )
        case .health:
            AmbientBackdropView(
                tint: Color(red: 0.14, green: 0.76, blue: 0.62),
                secondaryTint: Color(red: 0.24, green: 0.52, blue: 0.98)
            )
        case .settings:
            AmbientBackdropView(
                tint: Color(red: 0.44, green: 0.48, blue: 0.72),
                secondaryTint: Color(red: 0.28, green: 0.56, blue: 0.88)
            )
        }
    }

    private func floatingStatusBanner(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: viewModel.lastErrorNeedsPermission ? "exclamationmark.shield.fill" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(viewModel.lastErrorNeedsPermission ? .orange : .green)

            Text(text)
                .font(.callout.weight(.medium))
                .lineLimit(2)

            Spacer(minLength: 8)

            if viewModel.lastErrorNeedsPermission {
                Button("Obtener Permiso") {
                    viewModel.openFullDiskAccessSettings()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Button {
                viewModel.lastCleanBanner = nil
                viewModel.lastErrorNeedsPermission = false
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .background(Color.primary.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    (viewModel.lastErrorNeedsPermission ? Color.orange : Color.green).opacity(0.35),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.12), radius: 14, y: 6)
    }
}
