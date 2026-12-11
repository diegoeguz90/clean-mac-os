import SwiftUI
import CleanMacCore

struct DashboardView: View {
    @Bindable var viewModel: MainViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                apfsCard
                progressCard
                if !viewModel.scanResults.isEmpty {
                    breakdownSection
                }
            }
            .padding(24)
        }
        .onAppear {
            viewModel.refreshDiskSpace()
        }
    }

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Diagnóstico de Software")
                    .font(.largeTitle.bold())
                Text("Escanea cachés, logs, entornos de desarrollo y snapshots APFS sin borrar nada automáticamente.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                viewModel.startScan()
            } label: {
                Label(viewModel.isScanning ? "Escaneando..." : "Iniciar Diagnóstico", systemImage: "play.fill")
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.isScanning)
        }
    }

    private var apfsCard: some View {
        GroupBox {
            if let disk = viewModel.diskSpace {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(disk.volumeName, systemImage: "internaldrive.fill")
                            .font(.headline)
                        Spacer()
                        Text("\(formatBytes(disk.usedBytes)) usados de \(formatBytes(disk.totalBytes))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    ProgressView(value: disk.usedFraction)
                        .progressViewStyle(.linear)
                        .tint(disk.usedFraction > 0.85 ? .red : .accentColor)

                    HStack(spacing: 24) {
                        statPill(title: "Usado", value: formatBytes(disk.usedBytes), color: .blue)
                        statPill(title: "Disponible", value: formatBytes(disk.availableBytes), color: .green)
                        statPill(title: "Purgable APFS", value: formatBytes(disk.purgeableBytes), color: .orange)
                        Spacer()
                        Button("Actualizar") {
                            viewModel.refreshDiskSpace()
                        }
                        .buttonStyle(.link)
                    }
                }
                .padding(8)
            } else {
                Text("No se pudo leer la capacidad del volumen APFS.")
                    .foregroundStyle(.secondary)
                    .padding(8)
            }
        }
    }

    @ViewBuilder
    private var progressCard: some View {
        if viewModel.isScanning || viewModel.scanProgress > 0 {
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(viewModel.scanStatusText)
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text("\(Int(viewModel.scanProgress * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: viewModel.scanProgress)
                        .progressViewStyle(.linear)
                }
                .padding(8)
            }
        }
    }

    private var breakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Desglose por Categoría")
                    .font(.title3.bold())
                Spacer()
                Button("Ir a Selección Granular →") {
                    viewModel.selectedSection = .results
                }
                .buttonStyle(.link)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(viewModel.scanResults) { node in
                    GroupBox {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: node.category.sfSymbol)
                                    .foregroundStyle(.tint)
                                Text(node.name)
                                    .font(.headline)
                                    .lineLimit(1)
                            }
                            Text(node.isSnapshot ? "\(node.children.count) snapshots" : formatBytes(node.sizeBytes))
                                .font(.title2.bold().monospacedDigit())
                            Text("Marcado: \(formatBytes(node.selectedBytes))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                    }
                }
            }
        }
    }

    private func statPill(title: String, value: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(title):")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.bold().monospacedDigit())
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
