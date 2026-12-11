import SwiftUI
import CleanMacCore

struct DryRunModalView: View {
    @Bindable var viewModel: MainViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let summary = viewModel.buildDryRunSummary()

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.title)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading) {
                    Text("Confirmación de Limpieza (Dry Run)")
                        .font(.title2.bold())
                    Text("Revisa exactamente qué se va a procesar antes de continuar.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Elementos seleccionados:")
                        Spacer()
                        Text("\(summary.totalItems)")
                            .bold()
                    }
                    HStack {
                        Text("Espacio estimado a liberar:")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: summary.totalBytes, countStyle: .file))
                            .bold()
                    }
                    if summary.snapshotCount > 0 {
                        HStack {
                            Text("Snapshots locales de Time Machine:")
                            Spacer()
                            Text("\(summary.snapshotCount)")
                                .bold()
                        }
                    }
                }
                .padding(6)
            }

            Toggle("Eliminar permanentemente (omitir Papelera)", isOn: $viewModel.cleanPermanently)
                .toggleStyle(.switch)

            if viewModel.cleanPermanently {
                Text("⚠️ El borrado permanente no se puede deshacer.")
                    .font(.caption)
                    .foregroundStyle(.red)
            } else {
                Text("Los archivos y carpetas se enviarán a la Papelera por seguridad.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            List(summary.targets.prefix(100)) { item in
                HStack {
                    Text(item.name)
                        .lineLimit(1)
                    Spacer()
                    Text(item.isSnapshot ? "Snapshot" : ByteCountFormatter.string(fromByteCount: item.sizeBytes, countStyle: .file))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack {
                Button("Cancelar") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Spacer()
                Button(viewModel.cleanPermanently ? "Eliminar Permanentemente" : "Mover a la Papelera") {
                    viewModel.executeClean()
                }
                .buttonStyle(.borderedProminent)
                .tint(viewModel.cleanPermanently ? .red : .accentColor)
            }
        }
        .padding(24)
        .frame(width: 540)
    }
}
