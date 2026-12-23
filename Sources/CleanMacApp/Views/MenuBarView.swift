import SwiftUI
import AppKit
import CleanMacCore

struct MenuBarView: View {
    @Bindable var viewModel: MainViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(CleanMacTheme.smartCareGradient)
                        .frame(width: 28, height: 28)
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("CleanMac")
                        .font(.headline.weight(.bold))
                    Text(viewModel.isScanning ? "Escaneando tu Mac..." : "Monitor rápido de disco")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    viewModel.refreshDiskSpace()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help("Actualizar espacio APFS")
            }

            Divider()

            // APFS Storage summary
            if let disk = viewModel.diskSpace {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(disk.volumeName, systemImage: "internaldrive.fill")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text("\(Int(disk.usedFraction * 100))% usado")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.09))
                            Capsule()
                                .fill(disk.usedFraction > 0.85 ? CleanMacTheme.dangerGradient : CleanMacTheme.primaryGradient)
                                .frame(width: max(6, geo.size.width * disk.usedFraction))
                        }
                    }
                    .frame(height: 6)

                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Disponible")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(formatBytes(disk.availableBytes))
                                .font(.callout.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color(red: 0.16, green: 0.76, blue: 0.56))
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("Purgable APFS")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(formatBytes(disk.purgeableBytes))
                                .font(.callout.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding(10)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            // 30-day recovered summary
            HStack {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Text("Liberado (30 días):")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formatBytes(viewModel.freedLast30Days))
                    .font(.caption.weight(.bold).monospacedDigit())
            }
            .padding(.horizontal, 4)

            // Quick Actions
            VStack(spacing: 8) {
                Button {
                    openMainWindow()
                    viewModel.selectedSection = .dashboard
                    if !viewModel.isScanning {
                        viewModel.startScan()
                    }
                } label: {
                    HStack {
                        Image(systemName: viewModel.isScanning ? "hourglass" : "sparkles")
                        Text(viewModel.isScanning ? "Ver escaneo en curso..." : "Analizar Mac ahora")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(GlowingPillButtonStyle(gradient: CleanMacTheme.smartCareGradient, compact: true))

                HStack(spacing: 8) {
                    Button {
                        openMainWindow()
                    } label: {
                        Label("Abrir CleanMac", systemImage: "macwindow")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        Label("Salir", systemImage: "power")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .padding(14)
        .frame(width: 280)
        .onAppear {
            AppDelegate.shared?.openMainWindowAction = { [openWindow] in
                openWindow(id: "main")
            }
            viewModel.refreshDiskSpace()
        }
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
