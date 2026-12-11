import SwiftUI
import AppKit
import CleanMacCore

struct SettingsView: View {
    @Bindable var viewModel: MainViewModel

    var body: some View {
        Form {
            Section("Categorías de Escaneo") {
                ForEach(ScanCategory.allCases) { category in
                    Toggle(isOn: Binding(
                        get: { viewModel.config.enabledCategories.contains(category) },
                        set: { enabled in
                            if enabled {
                                viewModel.config.enabledCategories.insert(category)
                            } else {
                                viewModel.config.enabledCategories.remove(category)
                            }
                        }
                    )) {
                        VStack(alignment: .leading) {
                            Text(category.displayName)
                            Text(category.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Criterios y Seguridad") {
                Stepper("Antigüedad mínima: \(viewModel.config.minimumAgeDays) días", value: $viewModel.config.minimumAgeDays, in: 0...365)
                Stepper("Umbral de archivo grande (desmarcado): \(viewModel.config.largeFileThresholdMB) MB", value: $viewModel.config.largeFileThresholdMB, in: 50...10000, step: 50)
                Toggle("Efectos de sonido del sistema", isOn: $viewModel.soundEnabled)
            }

            Section("Rutas Protegidas / Lista de Exclusiones") {
                if viewModel.config.excludedPaths.isEmpty {
                    Text("No hay exclusiones personalizadas.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.config.excludedPaths, id: \.self) { path in
                        HStack {
                            Text(path)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Button("Quitar") {
                                viewModel.config.excludedPaths.removeAll { $0 == path }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                Button("Añadir carpeta o archivo excluido...") {
                    pickExcludedPath()
                }
            }

            Section("Protección por Defecto") {
                Text("Siempre protegidos salvo configuración explícita: Documents, Desktop, CloudStorage, Pictures, Keychains y .ssh.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Configuración")
    }

    private func pickExcludedPath() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Excluir"
        if panel.runModal() == .OK {
            for url in panel.urls {
                let norm = PathGuard.normalizePath(url.path)
                if !viewModel.config.excludedPaths.contains(norm) {
                    viewModel.config.excludedPaths.append(norm)
                }
            }
        }
    }
}
