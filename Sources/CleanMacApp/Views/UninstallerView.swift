import SwiftUI
import UniformTypeIdentifiers
import AppKit
import CleanMacCore

struct UninstallerView: View {
    @Bindable var viewModel: MainViewModel
    @State private var isDropTargeted = false

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Aplicaciones")
                        .font(.headline)
                    Spacer()
                    Button("Actualizar") {
                        viewModel.loadInstalledApps()
                    }
                    .buttonStyle(.borderless)
                }

                dropZone

                List(viewModel.installedApps, id: \.self) { appURL in
                    Button {
                        viewModel.inspectApp(at: appURL)
                    } label: {
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
                                .resizable()
                                .frame(width: 24, height: 24)
                            Text(appURL.deletingPathExtension().lastPathComponent)
                                .lineLimit(1)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
            .frame(minWidth: 240, maxWidth: 320)

            VStack(spacing: 0) {
                if !viewModel.hasFullDiskAccess {
                    permissionBanner
                }
                detailPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            if viewModel.installedApps.isEmpty {
                viewModel.loadInstalledApps()
            }
        }
    }

    private var permissionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Permiso requerido: Acceso Total al Disco")
                    .font(.callout.bold())
                Text("macOS protege ~/Library/Containers y datos de otras apps. Sin este permiso la desinstalación puede ser parcial.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Mostrar en Finder") {
                viewModel.revealAppInFinder()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button("Obtener Permiso") {
                viewModel.openFullDiskAccessSettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Button("Comprobar") {
                viewModel.refreshPermissions()
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.orange.opacity(0.12))
    }

    private var dropZone: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5]))
            .foregroundStyle(isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.5))
            .frame(height: 64)
            .overlay {
                VStack(spacing: 4) {
                    Image(systemName: "arrow.down.app")
                    Text("Arrastra un .app aquí o selecciónalo abajo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                guard let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    if let url, url.pathExtension.lowercased() == "app" {
                        Task { @MainActor in
                            viewModel.inspectApp(at: url)
                        }
                    }
                }
                return true
            }
    }

    @ViewBuilder
    private var detailPane: some View {
        if viewModel.isInspectingApp {
            ProgressView("Buscando archivos asociados en ~/Library...")
        } else if let app = viewModel.inspectedApp {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.appPath))
                        .resizable()
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name)
                            .font(.title2.bold())
                        Text(app.bundleIdentifier ?? app.appPath)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if app.requiresAdminPrivileges {
                        Label("Requiere Admin (root:wheel)", systemImage: "lock.shield")
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.orange.opacity(0.15), in: Capsule())
                            .foregroundStyle(.orange)
                    }
                }

                Text("Archivos asociados detectados (\(app.associatedItems.count)):")
                    .font(.headline)

                if app.associatedItems.isEmpty {
                    Text("No se encontraron restos adicionales en ~/Library.")
                        .foregroundStyle(.secondary)
                        .frame(maxHeight: .infinity)
                } else {
                    List(app.associatedItems) { item in
                        HStack {
                            Button {
                                viewModel.toggleAssociatedItem(id: item.id)
                            } label: {
                                Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(item.isSelected ? Color.accentColor : Color.secondary)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading) {
                                Text(item.kind)
                                    .font(.caption.bold())
                                Text(item.path)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Text(ByteCountFormatter.string(fromByteCount: item.sizeBytes, countStyle: .file))
                                .font(.callout.monospacedDigit())
                        }
                    }
                }

                Divider()

                HStack {
                    Toggle("Eliminar permanentemente", isOn: $viewModel.uninstallPermanently)
                    Spacer()
                    Text("Total: \(ByteCountFormatter.string(fromByteCount: app.totalSelectedBytes, countStyle: .file))")
                        .font(.headline.monospacedDigit())
                    Button("Desinstalar App y Restos") {
                        viewModel.uninstallInspectedApp()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
            }
            .padding(24)
        } else {
            ContentUnavailableView(
                "Desinstalador Limpio",
                systemImage: "trash.slash",
                description: Text("Selecciona o arrastra una aplicación de /Applications para inspeccionar sus restos en ~/Library.")
            )
        }
    }
}
