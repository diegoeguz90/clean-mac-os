import SwiftUI
import AppKit
import CleanMacCore

struct SettingsView: View {
    @Bindable var viewModel: MainViewModel
    @ObservedObject private var notificationManager = NotificationManager.shared

    var body: some View {
        Form {
            Section("Permisos de macOS") {
                HStack(spacing: 12) {
                    Image(systemName: viewModel.hasFullDiskAccess ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .foregroundStyle(viewModel.hasFullDiskAccess ? .green : .orange)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Acceso Total al Disco")
                            .font(.body.weight(.medium))
                        Text(viewModel.hasFullDiskAccess
                             ? "Concedido. CleanMac puede eliminar Contenedores y restos protegidos."
                             : "Requerido para desinstalar apps por completo (~/Library/Containers).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !viewModel.hasFullDiskAccess {
                        Button("Mostrar en Finder") {
                            viewModel.revealAppInFinder()
                        }
                        Button("Obtener Permiso") {
                            viewModel.openFullDiskAccessSettings()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Button("Comprobar") {
                        viewModel.refreshPermissions()
                    }
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Gestión de Aplicaciones")
                        Text("Permite a CleanMac mover o eliminar apps en /Applications.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Abrir Ajustes") {
                        viewModel.openAppManagementSettings()
                    }
                }
            }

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
                        HStack(spacing: 8) {
                            Image(systemName: category.sfSymbol)
                                .foregroundStyle(CleanMacTheme.categoryColor(category))
                                .frame(width: 18)
                            VStack(alignment: .leading) {
                                Text(category.displayName)
                                Text(category.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section("Criterios y Alertas") {
                Stepper("Antigüedad mínima: \(viewModel.config.minimumAgeDays) días", value: $viewModel.config.minimumAgeDays, in: 0...365)
                Stepper("Umbral de archivo grande (desmarcado): \(viewModel.config.largeFileThresholdMB) MB", value: $viewModel.config.largeFileThresholdMB, in: 50...10000, step: 50)
                Toggle("Efectos de sonido del sistema", isOn: $viewModel.soundEnabled)
                Toggle("Mostrar monitor rápido en la barra de menú", isOn: $viewModel.showMenuBarExtra)

                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Notificaciones nativas (solo eventos importantes)", isOn: $notificationManager.isSystemNotificationsEnabled)
                    Text("Notifica limpiezas, desinstalaciones, avisos de permisos y escaneos grandes cuando la app está en segundo plano.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if notificationManager.authorizationStatus == .denied {
                    HStack {
                        Text("Permiso de notificaciones denegado en Ajustes del Sistema.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("Abrir Ajustes") {
                            notificationManager.openSystemNotificationSettings()
                        }
                        .controlSize(.small)
                    }
                }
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
        .scrollContentBackground(.hidden)
        .navigationTitle("Ajustes")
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
