import SwiftUI
import AppKit
import CleanMacCore

struct SpaceLensView: View {
    @Bindable var viewModel: MainViewModel
    @State private var itemPendingTrash: SpaceLensItem?

    private let palette: [Color] = [
        Color(red: 0.16, green: 0.68, blue: 0.98),
        Color(red: 0.46, green: 0.38, blue: 0.96),
        Color(red: 0.88, green: 0.32, blue: 0.66),
        Color(red: 0.16, green: 0.78, blue: 0.58),
        Color(red: 0.96, green: 0.58, blue: 0.18),
        Color(red: 0.32, green: 0.52, blue: 0.98),
        Color(red: 0.72, green: 0.44, blue: 0.94)
    ]

    var body: some View {
        VStack(spacing: 0) {
            topControlsBar
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)

            if viewModel.isScanningSpaceLens {
                scanningLensStage
            } else if let snapshot = viewModel.spaceLensSnapshot {
                lensContent(snapshot)
            } else {
                emptyLensStage
            }
        }
        .onAppear {
            if viewModel.spaceLensSnapshot == nil && !viewModel.isScanningSpaceLens {
                viewModel.analyzeSpaceLens()
            }
        }
        .confirmationDialog(
            "¿Mover a la Papelera?",
            isPresented: Binding(
                get: { itemPendingTrash != nil },
                set: { if !$0 { itemPendingTrash = nil } }
            ),
            presenting: itemPendingTrash
        ) { item in
            Button("Mover «\(item.name)» a la Papelera", role: .destructive) {
                viewModel.trashSpaceLensItem(item)
                itemPendingTrash = nil
            }
            Button("Cancelar", role: .cancel) {
                itemPendingTrash = nil
            }
        } message: { item in
            Text("Se moverá \(item.name) (\(formatBytes(item.sizeBytes))) a la Papelera. Podrás recuperarlo desde la Papelera si lo necesitas.")
        }
    }

    // MARK: - Top Controls & Breadcrumbs

    private var topControlsBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    titleBlock
                    Spacer()
                    presetButtons
                }
                VStack(alignment: .leading, spacing: 10) {
                    titleBlock
                    ScrollView(.horizontal, showsIndicators: false) {
                        presetButtons
                    }
                }
            }

            // Breadcrumb bar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(breadcrumbComponents.enumerated()), id: \.offset) { index, crumb in
                        if index > 0 {
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        Button {
                            viewModel.analyzeSpaceLens(path: crumb.path)
                        } label: {
                            Text(crumb.label)
                                .font(.caption.weight(index == breadcrumbComponents.count - 1 ? .semibold : .regular))
                                .foregroundStyle(index == breadcrumbComponents.count - 1 ? .primary : .secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(
                                        index == breadcrumbComponents.count - 1
                                            ? Color.accentColor.opacity(0.16)
                                            : Color.primary.opacity(0.05)
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.isScanningSpaceLens)
                    }
                }
            }
        }
        .glassCard(cornerRadius: 16, padding: 14)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Space Lens")
                .font(.title2.weight(.bold))
            Text("Mapa visual interactivo de carpetas y archivos pesados (respetando PathGuard).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var presetButtons: some View {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return HStack(spacing: 8) {
            presetButton("Inicio", icon: "house.fill", path: home)
            presetButton("Descargas", icon: "arrow.down.circle.fill", path: (home as NSString).appendingPathComponent("Downloads"))
            presetButton("Library", icon: "books.vertical.fill", path: (home as NSString).appendingPathComponent("Library"))
            presetButton("Apps", icon: "app.badge.fill", path: "/Applications")

            Button {
                pickCustomFolder()
            } label: {
                Label("Elegir...", systemImage: "folder.badge.plus")
                    .font(.caption.weight(.medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(viewModel.isScanningSpaceLens)
        }
    }

    private func presetButton(_ title: String, icon: String, path: String) -> some View {
        let isActive = PathGuard.normalizePath(viewModel.spaceLensPath) == PathGuard.normalizePath(path)
        return Button {
            viewModel.analyzeSpaceLens(path: path)
        } label: {
            Label(title, systemImage: icon)
                .font(.caption.weight(.medium))
        }
        .buttonStyle(.bordered)
        .tint(isActive ? .accentColor : nil)
        .controlSize(.small)
        .disabled(viewModel.isScanningSpaceLens)
    }

    // MARK: - Stages

    private var scanningLensStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 20) {
                    OrbitalActivityView(
                        size: 152,
                        progress: nil,
                        accentColors: [
                            Color(red: 0.16, green: 0.72, blue: 0.98),
                            Color(red: 0.46, green: 0.36, blue: 0.96),
                            Color(red: 0.16, green: 0.78, blue: 0.58)
                        ],
                        systemImage: "circle.hexagongrid.fill"
                    )

                    VStack(spacing: 8) {
                        Text("Construyendo mapa de espacio")
                            .font(.title2.weight(.bold))

                        HStack(spacing: 8) {
                            Text(viewModel.spaceLensStatusText.isEmpty ? "Calculando tamaños..." : viewModel.spaceLensStatusText)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            AnimatedActivityDots(color: Color(red: 0.24, green: 0.60, blue: 0.98))
                        }
                    }

                    Button {
                        viewModel.cancelSpaceLensScan()
                    } label: {
                        Label("Cancelar", systemImage: "xmark.circle")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
                .padding(24)
            }
        }
    }

    private var emptyLensStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(CleanMacTheme.primaryGradient)
                    Text("Explora qué ocupa espacio en tu Mac")
                        .font(.title3.weight(.bold))
                    Button {
                        viewModel.analyzeSpaceLens()
                    } label: {
                        Label("Analizar carpeta actual", systemImage: "sparkles")
                    }
                    .buttonStyle(GlowingPillButtonStyle(gradient: CleanMacTheme.primaryGradient, compact: true))
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
                .padding(24)
            }
        }
    }

    private func lensContent(_ snapshot: SpaceLensSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Summary strip
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(formatBytes(snapshot.totalBytes))
                            .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(CleanMacTheme.primaryGradient)
                        Text("\(snapshot.items.count) elementos analizados en \(URL(fileURLWithPath: snapshot.rootPath).lastPathComponent)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if snapshot.skippedProtectedCount > 0 {
                        Label("\(snapshot.skippedProtectedCount) protegidos omitidos", systemImage: "lock.shield.fill")
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.orange.opacity(0.14), in: Capsule())
                            .foregroundStyle(.orange)
                    }
                    Button {
                        viewModel.analyzeSpaceLens(path: snapshot.rootPath)
                    } label: {
                        Label("Actualizar", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .glassCard(cornerRadius: 14, padding: 14)

                if snapshot.items.isEmpty {
                    ContentUnavailableView(
                        "Carpeta vacía o protegida",
                        systemImage: "folder",
                        description: Text("No hay elementos visibles para analizar en esta ubicación.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 240)
                    .glassCard(cornerRadius: 16, padding: 16)
                } else {
                    // Proportional visual map (top 12 largest items)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Distribución visual (mayores elementos)")
                            .font(.headline)

                        // Proportional stacked bar
                        GeometryReader { geo in
                            HStack(spacing: 2) {
                                ForEach(Array(snapshot.items.prefix(8).enumerated()), id: \.element.id) { idx, item in
                                    let share = snapshot.totalBytes > 0 ? CGFloat(item.sizeBytes) / CGFloat(snapshot.totalBytes) : 0
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(palette[idx % palette.count])
                                        .frame(width: max(6, geo.size.width * share - 2))
                                        .help("\(item.name): \(formatBytes(item.sizeBytes))")
                                }
                            }
                        }
                        .frame(height: 16)
                        .clipShape(Capsule())

                        // Interactive visual tiles grid
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                            ForEach(Array(snapshot.items.prefix(12).enumerated()), id: \.element.id) { idx, item in
                                let color = palette[idx % palette.count]
                                let pct = snapshot.totalBytes > 0 ? Double(item.sizeBytes) / Double(snapshot.totalBytes) * 100 : 0
                                visualTile(item: item, color: color, percent: pct)
                            }
                        }
                    }
                    .glassCard(cornerRadius: 16, padding: 16)

                    // Complete ranked list
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("Detalle ordenado por tamaño")
                                .font(.headline)
                            Spacer()
                            Text("Haz clic en una carpeta para explorar")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        Divider()

                        LazyVStack(spacing: 0) {
                            ForEach(Array(snapshot.items.enumerated()), id: \.element.id) { idx, item in
                                let color = palette[idx % palette.count]
                                let ratio = snapshot.totalBytes > 0 ? Double(item.sizeBytes) / Double(snapshot.totalBytes) : 0
                                rankedRow(item: item, color: color, ratio: ratio)
                                if idx < snapshot.items.count - 1 {
                                    Divider().padding(.leading, 44)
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
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    private func visualTile(item: SpaceLensItem, color: Color, percent: Double) -> some View {
        let canDrillDown = item.isDirectory && !item.isPackage
        return Button {
            if canDrillDown {
                viewModel.analyzeSpaceLens(path: item.path)
            } else {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: item.isPackage ? "app.fill" : (item.isDirectory ? "folder.fill" : "doc.fill"))
                        .font(.title3)
                        .foregroundStyle(color)
                    Spacer()
                    Text(String(format: "%.1f%%", percent))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(color)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(color.opacity(0.14), in: Capsule())
                }

                Text(item.name)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack {
                    Text(formatBytes(item.sizeBytes))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if canDrillDown {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(12)
            .background(color.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(color.opacity(0.24), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func rankedRow(item: SpaceLensItem, color: Color, ratio: Double) -> some View {
        let canDrillDown = item.isDirectory && !item.isPackage
        return HStack(spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)

            Image(systemName: item.isPackage ? "app.fill" : (item.isDirectory ? "folder.fill" : "doc.fill"))
                .foregroundStyle(.secondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.body.weight(canDrillDown ? .medium : .regular))
                        .lineLimit(1)
                    if canDrillDown {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.06))
                        Capsule().fill(color.opacity(0.75))
                            .frame(width: max(4, geo.size.width * ratio))
                    }
                }
                .frame(height: 4)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if canDrillDown {
                    viewModel.analyzeSpaceLens(path: item.path)
                }
            }

            Spacer(minLength: 8)

            Text(formatBytes(item.sizeBytes))
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
            } label: {
                Image(systemName: "arrow.right.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Mostrar en Finder")

            if item.canSafelyTrash {
                Button {
                    itemPendingTrash = item
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red.opacity(0.85))
                }
                .buttonStyle(.plain)
                .help("Mover a la Papelera")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Helpers

    private var breadcrumbComponents: [(label: String, path: String)] {
        let normalized = PathGuard.normalizePath(viewModel.spaceLensPath)
        let home = PathGuard.normalizePath(FileManager.default.homeDirectoryForCurrentUser.path)

        if normalized == home {
            return [("Inicio", home)]
        }

        if normalized.hasPrefix(home + "/") {
            let rel = String(normalized.dropFirst(home.count + 1))
            let parts = rel.split(separator: "/").map(String.init)
            var crumbs: [(String, String)] = [("Inicio", home)]
            var running = home
            for part in parts {
                running = (running as NSString).appendingPathComponent(part)
                crumbs.append((part, running))
            }
            return crumbs
        }

        let parts = normalized.split(separator: "/").map(String.init)
        var crumbs: [(String, String)] = [("/", "/")]
        var running = ""
        for part in parts {
            running += "/" + part
            crumbs.append((part, running))
        }
        return crumbs
    }

    private func pickCustomFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Analizar"
        if panel.runModal() == .OK, let url = panel.url {
            viewModel.analyzeSpaceLens(path: url.path)
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
