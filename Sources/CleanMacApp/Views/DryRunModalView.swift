import SwiftUI
import CleanMacCore

struct DryRunModalView: View {
    @Bindable var viewModel: MainViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let summary = viewModel.buildDryRunSummary()

        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((viewModel.cleanPermanently ? Color.red : Color.orange).opacity(0.15))
                        .frame(width: 46, height: 46)
                    Image(systemName: viewModel.cleanPermanently ? "flame.fill" : "exclamationmark.shield.fill")
                        .font(.title2)
                        .foregroundStyle(viewModel.cleanPermanently ? .red : .orange)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Confirmación de Limpieza")
                        .font(.title2.weight(.bold))
                    Text("Revisa exactamente qué se procesará antes de continuar (Dry Run).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // Metrics strip
            HStack(spacing: 12) {
                metricBox(title: "Elementos", value: "\(summary.totalItems)")
                metricBox(
                    title: "Espacio estimado",
                    value: ByteCountFormatter.string(fromByteCount: summary.totalBytes, countStyle: .file)
                )
                if summary.snapshotCount > 0 {
                    metricBox(title: "Snapshots APFS", value: "\(summary.snapshotCount)")
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Toggle("Eliminar permanentemente (omitir Papelera)", isOn: $viewModel.cleanPermanently)
                    .toggleStyle(.switch)

                if viewModel.cleanPermanently {
                    Text("Atención: el borrado permanente no se puede deshacer.")
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text("Los archivos y carpetas se moverán a la Papelera por seguridad.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            List(summary.targets.prefix(100)) { item in
                HStack {
                    Image(systemName: item.isSnapshot ? "clock.arrow.circlepath" : (item.isDirectory ? "folder.fill" : "doc.fill"))
                        .foregroundStyle(.secondary)
                        .frame(width: 16)
                    Text(item.name)
                        .lineLimit(1)
                    Spacer()
                    Text(item.isSnapshot ? "Snapshot" : ByteCountFormatter.string(fromByteCount: item.sizeBytes, countStyle: .file))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.inset)
            .frame(height: 190)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            HStack {
                Button("Cancelar") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    viewModel.executeClean()
                } label: {
                    Text(viewModel.cleanPermanently ? "Eliminar Permanentemente" : "Mover a la Papelera")
                }
                .buttonStyle(
                    GlowingPillButtonStyle(
                        gradient: viewModel.cleanPermanently ? CleanMacTheme.dangerGradient : CleanMacTheme.primaryGradient,
                        compact: true
                    )
                )
            }
        }
        .padding(24)
        .frame(width: 560)
    }

    private func metricBox(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}
