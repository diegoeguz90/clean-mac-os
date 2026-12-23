import SwiftUI
import CleanMacCore

struct HealthView: View {
    @Bindable var viewModel: MainViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Minimalist Header
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Salud del Sistema")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                        Text("Mantenimiento rápido de entornos de desarrollo e inspección de agentes de inicio de terceros.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        viewModel.loadLaunchItems()
                    } label: {
                        Label("Recargar Agentes", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                }

                // Responsive maintenance action cards
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 14)], spacing: 14) {
                    maintenanceCard(
                        title: "Homebrew Cleanup",
                        subtitle: "Ejecuta brew autoremove y cleanup de fórmulas antiguas.",
                        icon: "mug.fill",
                        accent: Color(red: 0.96, green: 0.58, blue: 0.18),
                        buttonTitle: "Ejecutar"
                    ) {
                        viewModel.runHomebrewMaintenance()
                    }

                    maintenanceCard(
                        title: "Cachés uv / npm",
                        subtitle: "Limpia cachés temporales de paquetes Python (uv) y Node (npm).",
                        icon: "terminal.fill",
                        accent: Color(red: 0.16, green: 0.76, blue: 0.62),
                        buttonTitle: "Limpiar"
                    ) {
                        viewModel.runDevMaintenance()
                    }
                }

            // Live maintenance activity / output console
            if viewModel.isRunningMaintenance || !viewModel.maintenanceOutput.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        if viewModel.isRunningMaintenance {
                            ProgressView()
                                .controlSize(.small)
                            Text(viewModel.maintenanceStatusText)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            AnimatedActivityDots(color: Color(red: 0.16, green: 0.76, blue: 0.62))
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .font(.caption)
                            Text("Salida del último mantenimiento")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    ScrollView {
                        Text(viewModel.maintenanceOutput)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 110)
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .glassCard(cornerRadius: 16, padding: 14)
            }

            // Third-party LaunchAgents / LaunchDaemons card
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Label("LaunchAgents y LaunchDaemons de terceros", systemImage: "bolt.shield")
                        .font(.headline)
                    Spacer()
                    Text("\(viewModel.launchItems.count) detectados")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Divider()

                if viewModel.launchItems.isEmpty {
                    ContentUnavailableView(
                        "Sin agentes de terceros",
                        systemImage: "checkmark.shield",
                        description: Text("No se detectaron LaunchAgents ni LaunchDaemons de terceros.")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(viewModel.launchItems.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 12) {
                                Image(systemName: item.isEnabled ? "bolt.circle.fill" : "pause.circle")
                                    .font(.title3)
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

                                if item.runAtLoad {
                                    Text("RunAtLoad")
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(.orange.opacity(0.14), in: Capsule())
                                        .foregroundStyle(.orange)
                                }

                                Text(item.scope.rawValue)
                                    .font(.caption2.weight(.medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.primary.opacity(0.06), in: Capsule())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            if idx < viewModel.launchItems.count - 1 {
                                Divider().padding(.leading, 48)
                            }
                        }
                    }
                }
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            }
            .padding(22)
        }
        .onAppear {
            if viewModel.launchItems.isEmpty {
                viewModel.loadLaunchItems()
            }
        }
    }

    private func maintenanceCard(
        title: String,
        subtitle: String,
        icon: String,
        accent: Color,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.14))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .controlSize(.regular)
                .disabled(viewModel.isRunningMaintenance)
        }
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 16, padding: 14)
    }
}
