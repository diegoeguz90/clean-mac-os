import SwiftUI
import UniformTypeIdentifiers
import AppKit
import CleanMacCore

struct UninstallerView: View {
    @Bindable var viewModel: MainViewModel
    @State private var isDropTargeted = false
    @State private var appSearchText = ""

    private var filteredApps: [URL] {
        guard !appSearchText.isEmpty else { return viewModel.installedApps }
        let query = appSearchText.lowercased()
        return viewModel.installedApps.filter {
            $0.deletingPathExtension().lastPathComponent.lowercased().contains(query)
        }
    }

    var body: some View {
        HSplitView {
            // Left column: Apps list & Drop Zone
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Aplicaciones")
                        .font(.title3.weight(.bold))
                    Spacer()
                    Text("\(viewModel.installedApps.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.06), in: Capsule())

                    Button {
                        viewModel.loadInstalledApps()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .disabled(viewModel.isUninstalling)
                    .help("Actualizar lista de aplicaciones")
                }

                // Inline app search
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Buscar app...", text: $appSearchText)
                        .textFieldStyle(.plain)
                        .font(.callout)
                    if !appSearchText.isEmpty {
                        Button {
                            appSearchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                dropZone

                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredApps, id: \.self) { appURL in
                            let isSelected = viewModel.selectedAppURL == appURL
                            Button {
                                viewModel.inspectApp(at: appURL)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
                                        .resizable()
                                        .frame(width: 26, height: 26)
                                    Text(appURL.deletingPathExtension().lastPathComponent)
                                        .font(.callout.weight(isSelected ? .semibold : .regular))
                                        .lineLimit(1)
                                    Spacer()
                                    if isSelected {
                                        Image(systemName: "chevron.right")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isUninstalling)
                        }
                    }
                }
            }
            .padding(16)
            .frame(minWidth: 250, idealWidth: 270, maxWidth: 320)
            .background(.ultraThinMaterial)

            // Right column: Permission banner + Detail / Animation stage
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
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                permissionBannerInfo
                Spacer()
                permissionBannerButtons
            }
            VStack(alignment: .leading, spacing: 8) {
                permissionBannerInfo
                permissionBannerButtons
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(.orange.opacity(0.10))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var permissionBannerInfo: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.shield.fill")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Permiso recomendado: Acceso Total al Disco")
                    .font(.callout.weight(.semibold))
                Text("macOS protege ~/Library/Containers y datos de otras apps. Sin este permiso la desinstalación puede ser parcial.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var permissionBannerButtons: some View {
        HStack(spacing: 8) {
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
    }

    private var dropZone: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(
                style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
            )
            .foregroundStyle(isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.35))
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isDropTargeted ? Color.accentColor.opacity(0.08) : Color.primary.opacity(0.02))
            )
            .frame(height: 58)
            .overlay {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.app.fill")
                        .font(.title3)
                        .foregroundStyle(isDropTargeted ? Color.accentColor : Color.secondary)
                    Text("Arrastra un .app aquí")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .animation(.easeOut(duration: 0.15), value: isDropTargeted)
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                guard !viewModel.isUninstalling, let provider = providers.first else { return false }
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
        if viewModel.isUninstalling {
            uninstallingAnimationStage
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
        } else if viewModel.isInspectingApp {
            inspectingAnimationStage
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
        } else if let app = viewModel.inspectedApp {
            inspectedAppDetail(app)
                .transition(.opacity)
        } else {
            emptyStateStage
        }
    }

    private var inspectingAnimationStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 22) {
                    let appIcon = viewModel.selectedAppURL.map { NSWorkspace.shared.icon(forFile: $0.path) }
                    OrbitalActivityView(
                        size: 148,
                        progress: nil,
                        accentColors: [
                            Color(red: 0.16, green: 0.72, blue: 0.98),
                            Color(red: 0.46, green: 0.36, blue: 0.96)
                        ],
                        systemImage: "magnifyingglass",
                        appImage: appIcon
                    )

                    VStack(spacing: 8) {
                        Text("Analizando \(viewModel.inspectingAppName)")
                            .font(.title2.weight(.bold))

                        HStack(spacing: 8) {
                            Text("Buscando contenedores, cachés y restos en ~/Library")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            AnimatedActivityDots(color: Color(red: 0.24, green: 0.58, blue: 0.98))
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
    }

    private var uninstallingAnimationStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 22) {
                    let appIcon = viewModel.selectedAppURL.map { NSWorkspace.shared.icon(forFile: $0.path) }
                    OrbitalActivityView(
                        size: 156,
                        progress: nil,
                        accentColors: [
                            Color(red: 0.96, green: 0.32, blue: 0.38),
                            Color(red: 0.88, green: 0.24, blue: 0.58),
                            Color(red: 0.98, green: 0.58, blue: 0.18)
                        ],
                        systemImage: "trash.fill",
                        appImage: appIcon
                    )

                    VStack(spacing: 8) {
                        Text("Desinstalando \(viewModel.uninstallingAppName)")
                            .font(.title2.weight(.bold))

                        HStack(spacing: 8) {
                            Text(viewModel.uninstallPermanently
                                 ? "Eliminando aplicación y archivos asociados permanentemente"
                                 : "Moviendo aplicación y restos seleccionados a la Papelera")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            AnimatedActivityDots(color: Color(red: 0.94, green: 0.32, blue: 0.44))
                        }

                        Text("Por favor espera, esto puede tomar unos segundos si la app requiere privilegios de administrador.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 420)
                            .padding(.top, 4)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
    }

    private func inspectedAppDetail(_ app: AppBundleInfo) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // App Hero Card
            HStack(spacing: 16) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.appPath))
                    .resizable()
                    .frame(width: 54, height: 54)
                    .shadow(color: Color.black.opacity(0.12), radius: 6, y: 3)

                VStack(alignment: .leading, spacing: 3) {
                    Text(app.name)
                        .font(.title2.weight(.bold))
                    Text(app.bundleIdentifier ?? app.appPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Paquete .app: \(ByteCountFormatter.string(fromByteCount: app.appSizeBytes, countStyle: .file))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if app.requiresAdminPrivileges {
                    Label("Requiere Admin", systemImage: "lock.shield.fill")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.orange.opacity(0.14), in: Capsule())
                        .foregroundStyle(.orange)
                }
            }
            .glassCard(cornerRadius: 16, padding: 16)

            // Associated items card
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Archivos asociados detectados")
                        .font(.headline)
                    Spacer()
                    Text("\(app.associatedItems.count) elementos")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Divider()

                if app.associatedItems.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("No se encontraron restos adicionales en ~/Library.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(app.associatedItems) { item in
                        HStack(spacing: 10) {
                            Button {
                                viewModel.toggleAssociatedItem(id: item.id)
                            } label: {
                                Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(item.isSelected ? Color.accentColor : Color.secondary.opacity(0.6))
                                    .font(.system(size: 16))
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.kind)
                                    .font(.caption.weight(.semibold))
                                Text(item.path)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Text(ByteCountFormatter.string(fromByteCount: item.sizeBytes, countStyle: .file))
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)

                            Button {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
                            } label: {
                                Image(systemName: "arrow.right.circle")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Mostrar en Finder")
                        }
                        .padding(.vertical, 2)
                    }
                    .listStyle(.inset)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Bottom action bar
            HStack(spacing: 14) {
                Toggle("Eliminar permanentemente", isOn: $viewModel.uninstallPermanently)
                    .toggleStyle(.switch)
                    .controlSize(.small)

                Spacer()

                VStack(alignment: .trailing, spacing: 1) {
                    Text("Total a liberar")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(ByteCountFormatter.string(fromByteCount: app.totalSelectedBytes, countStyle: .file))
                        .font(.headline.monospacedDigit())
                }

                Button {
                    viewModel.uninstallInspectedApp()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                        Text("Desinstalar")
                    }
                }
                .buttonStyle(GlowingPillButtonStyle(gradient: CleanMacTheme.dangerGradient, compact: true))
            }
            .glassCard(cornerRadius: 14, padding: 14)
        }
        .padding(20)
    }

    private var emptyStateStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color(red: 0.90, green: 0.34, blue: 0.56).opacity(0.20), .clear],
                                    center: .center,
                                    startRadius: 12,
                                    endRadius: 72
                                )
                            )
                            .frame(width: 144, height: 144)

                        Circle()
                            .fill(.regularMaterial)
                            .frame(width: 88, height: 88)
                            .overlay(Circle().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))

                        Image(systemName: "trash.slash.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(CleanMacTheme.dangerGradient)
                    }

                    VStack(spacing: 6) {
                        Text("Desinstalador Limpio")
                            .font(.title2.weight(.bold))
                        Text("Selecciona una aplicación de la lista o arrastra un .app para inspeccionar y eliminar sus restos en ~/Library.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 380)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
    }
}
