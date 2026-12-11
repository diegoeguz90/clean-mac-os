import SwiftUI
import CleanMacCore

struct HealthView: View {
    @Bindable var viewModel: MainViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Salud del Sistema")
                        .font(.largeTitle.bold())
                    Text("Inspección de LaunchAgents/LaunchDaemons de terceros y mantenimiento rápido de entornos.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Recargar Agentes") {
                    viewModel.loadLaunchItems()
                }
            }

            HStack(spacing: 12) {
                Button {
                    viewModel.runHomebrewMaintenance()
                } label: {
                    Label("Homebrew Cleanup & Autoremove", systemImage: "mug")
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isRunningMaintenance)

                Button {
                    viewModel.runDevMaintenance()
                } label: {
                    Label("Limpiar Cachés uv / npm", systemImage: "terminal")
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isRunningMaintenance)

                if viewModel.isRunningMaintenance {
                    ProgressView()
                        .scaleEffect(0.75)
                }
            }

            if !viewModel.maintenanceOutput.isEmpty {
                GroupBox("Salida de mantenimiento") {
                    ScrollView {
                        Text(viewModel.maintenanceOutput)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 120)
                }
            }

            Text("LaunchAgents y LaunchDaemons de terceros (\(viewModel.launchItems.count))")
                .font(.headline)

            List(viewModel.launchItems) { item in
                HStack {
                    Image(systemName: item.isEnabled ? "bolt.circle.fill" : "pause.circle")
                        .foregroundStyle(item.isEnabled ? .green : .secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.label)
                            .font(.body.weight(.medium))
                        Text(item.programPath ?? item.plistPath)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Text(item.scope.rawValue)
                        .font(.caption2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.secondary.opacity(0.15), in: Capsule())
                    if item.runAtLoad {
                        Text("RunAtLoad")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .padding(24)
        .onAppear {
            if viewModel.launchItems.isEmpty {
                viewModel.loadLaunchItems()
            }
        }
    }
}
