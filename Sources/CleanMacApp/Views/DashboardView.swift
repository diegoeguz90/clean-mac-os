import SwiftUI
import CleanMacCore

struct DashboardView: View {
    @Bindable var viewModel: MainViewModel
    @State private var selectedCategoryFilter: ScanCategory? = nil
    @State private var searchText: String = ""

    var body: some View {
        Group {
            if viewModel.isCleaning {
                cleaningStage
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else if viewModel.isScanning {
                scanningStage
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else if viewModel.hasCompletedScan && !viewModel.scanResults.isEmpty {
                resultsStage
                    .transition(.opacity)
            } else {
                idleHeroStage
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .animation(.easeInOut(duration: 0.30), value: viewModel.isScanning)
        .animation(.easeInOut(duration: 0.30), value: viewModel.isCleaning)
        .animation(.easeInOut(duration: 0.30), value: viewModel.hasCompletedScan)
        .onAppear {
            viewModel.refreshDiskSpace()
            viewModel.refreshHistory()
        }
    }

    // MARK: - Stage 1: Idle / Clean Hero (Responsive & Scrollable)

    private var idleHeroStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 12)

                    VStack(spacing: 20) {
                        if viewModel.hasCompletedScan && viewModel.scanResults.isEmpty {
                            cleanDoneEmblem
                            VStack(spacing: 8) {
                                Text("Tu Mac está impecable")
                                    .font(.system(size: 30, weight: .bold, design: .rounded))
                                Text("No se encontraron archivos innecesarios según tus criterios de seguridad.")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: 460)
                            }
                        } else {
                            idleSmartEmblem
                            VStack(spacing: 8) {
                                Text("Diagnóstico Inteligente")
                                    .font(.system(size: 32, weight: .bold, design: .rounded))
                                Text("Analiza cachés, logs, entornos de desarrollo y snapshots APFS en una sola vista. Nada se elimina sin tu confirmación.")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: 480)
                            }
                        }

                        Button {
                            selectedCategoryFilter = nil
                            searchText = ""
                            viewModel.startScan()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "sparkles")
                                Text(viewModel.hasCompletedScan ? "Analizar de nuevo" : "Iniciar Diagnóstico")
                            }
                        }
                        .buttonStyle(GlowingPillButtonStyle(gradient: CleanMacTheme.smartCareGradient))
                        .padding(.top, 4)
                    }

                    Spacer(minLength: 12)

                    // Responsive bottom cards: APFS Storage + 30-day Cleaning History
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 310), spacing: 14)],
                        spacing: 14
                    ) {
                        apfsStorageCard
                        cleaningHistoryCard
                    }
                    .frame(maxWidth: 780)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
    }

    private var idleSmartEmblem: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let breathe = 1.0 + sin(t * 1.8) * 0.035

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.22, green: 0.68, blue: 0.98).opacity(0.24),
                                Color(red: 0.62, green: 0.34, blue: 0.94).opacity(0.10),
                                .clear
                            ],
                            center: .center,
                            startRadius: 20,
                            endRadius: 88
                        )
                    )
                    .frame(width: 172, height: 172)
                    .scaleEffect(breathe)

                Circle()
                    .strokeBorder(CleanMacTheme.smartCareGradient.opacity(0.35), lineWidth: 1.5)
                    .frame(width: 124, height: 124)

                Circle()
                    .fill(.regularMaterial)
                    .frame(width: 100, height: 100)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.08), radius: 14, y: 6)

                Image(systemName: "sparkles")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(CleanMacTheme.smartCareGradient)
            }
        }
    }

    private var cleanDoneEmblem: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.green.opacity(0.24), .clear],
                        center: .center,
                        startRadius: 16,
                        endRadius: 84
                    )
                )
                .frame(width: 164, height: 164)

            Circle()
                .fill(.regularMaterial)
                .frame(width: 100, height: 100)
                .overlay(
                    Circle()
                        .strokeBorder(Color.green.opacity(0.35), lineWidth: 1.5)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 14, y: 6)

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(CleanMacTheme.successGradient)
        }
    }

    // MARK: - Stage 2: Scanning (Live Animation + Cancel Button)

    private var scanningStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 10)

                    OrbitalActivityView(
                        size: 164,
                        progress: viewModel.scanProgress,
                        accentColors: [
                            Color(red: 0.16, green: 0.72, blue: 0.98),
                            Color(red: 0.46, green: 0.36, blue: 0.96),
                            Color(red: 0.88, green: 0.32, blue: 0.66)
                        ],
                        systemImage: "magnifyingglass"
                    )

                    VStack(spacing: 8) {
                        Text("\(Int(viewModel.scanProgress * 100))%")
                            .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())

                        HStack(spacing: 8) {
                            Text(viewModel.scanStatusText)
                                .font(.headline.weight(.medium))
                                .foregroundStyle(.secondary)
                            AnimatedActivityDots(color: Color(red: 0.32, green: 0.56, blue: 0.98))
                        }
                    }

                    Button {
                        viewModel.cancelScan()
                    } label: {
                        Label("Cancelar escaneo", systemImage: "xmark.circle")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)

                    // Scrollable active categories strip
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(viewModel.config.enabledCategories).sorted { $0.rawValue < $1.rawValue }) { category in
                                HStack(spacing: 5) {
                                    Image(systemName: category.sfSymbol)
                                        .font(.caption2)
                                        .foregroundStyle(CleanMacTheme.categoryColor(category))
                                    Text(category.displayName)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(.regularMaterial, in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.07), lineWidth: 1))
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    .frame(maxWidth: 760)

                    Spacer(minLength: 10)

                    apfsStorageCard
                        .frame(maxWidth: 680)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
    }

    // MARK: - Stage 3: Cleaning (Live Animation)

    private var cleaningStage: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 22) {
                    OrbitalActivityView(
                        size: 168,
                        progress: nil,
                        accentColors: [
                            Color(red: 0.14, green: 0.78, blue: 0.56),
                            Color(red: 0.14, green: 0.68, blue: 0.96)
                        ],
                        systemImage: "wand.and.stars"
                    )

                    VStack(spacing: 8) {
                        Text("Limpiando tu Mac")
                            .font(.system(size: 28, weight: .bold, design: .rounded))

                        HStack(spacing: 8) {
                            Text(viewModel.cleaningStatusText)
                                .font(.headline.weight(.medium))
                                .foregroundStyle(.secondary)
                            AnimatedActivityDots(color: Color(red: 0.14, green: 0.76, blue: 0.60))
                        }

                        Text("Protegiendo automáticamente tus documentos y carpetas sensibles con PathGuard.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
    }

    // MARK: - Stage 4: Unified Results & Granular Selection

    private var resultsStage: some View {
        VStack(spacing: 12) {
            // Responsive summary hero bar
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    resultsSummaryText
                    Spacer()
                    resultsActionButtons
                }
                VStack(alignment: .leading, spacing: 12) {
                    resultsSummaryText
                    resultsActionButtons
                }
            }
            .glassCard(cornerRadius: 16, padding: 16)
            .padding(.horizontal, 20)
            .padding(.top, 16)

            // Category filter pills strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    categoryPill(
                        title: "Todas",
                        subtitle: formatBytes(viewModel.totalScannedBytes),
                        symbol: "square.grid.2x2",
                        color: Color.accentColor,
                        isSelected: selectedCategoryFilter == nil
                    ) {
                        selectedCategoryFilter = nil
                    }

                    ForEach(viewModel.scanResults) { node in
                        categoryPill(
                            title: node.name,
                            subtitle: node.isSnapshot ? "\(node.children.count) snapshots" : formatBytes(node.sizeBytes),
                            symbol: node.category.sfSymbol,
                            color: CleanMacTheme.categoryColor(node.category),
                            isSelected: selectedCategoryFilter == node.category
                        ) {
                            if selectedCategoryFilter == node.category {
                                selectedCategoryFilter = nil
                            } else {
                                selectedCategoryFilter = node.category
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }

            // Granular tree container (expands to fill remaining height & scrolls internally)
            GranularFileTreeView(
                viewModel: viewModel,
                categoryFilter: selectedCategoryFilter,
                searchText: $searchText
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
    }

    private var resultsSummaryText: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(formatBytes(viewModel.totalScannedBytes))
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(CleanMacTheme.smartCareGradient)
                Text("en \(viewModel.scanResults.count) categorías")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let disk = viewModel.diskSpace {
                Text("\(disk.volumeName): \(formatBytes(disk.availableBytes)) disponibles · \(formatBytes(disk.purgeableBytes)) purgables APFS")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var resultsActionButtons: some View {
        HStack(spacing: 10) {
            Button {
                selectedCategoryFilter = nil
                searchText = ""
                viewModel.startScan()
            } label: {
                Label("Re-analizar", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)

            Button {
                viewModel.prepareDryRun()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                    Text("Limpiar \(formatBytes(viewModel.totalSelectedBytes))")
                        .monospacedDigit()
                }
            }
            .buttonStyle(GlowingPillButtonStyle(gradient: CleanMacTheme.primaryGradient, compact: true))
            .disabled(viewModel.totalSelectedItems == 0 || viewModel.isCleaning)
            .opacity(viewModel.totalSelectedItems == 0 ? 0.5 : 1.0)
        }
    }

    private func categoryPill(
        title: String,
        subtitle: String,
        symbol: String,
        color: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(isSelected ? .white : color)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(isSelected ? color : color.opacity(0.14))
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? color.opacity(0.14) : Color.primary.opacity(0.03))
            )
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? color.opacity(0.65) : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - APFS & History Cards

    private var apfsStorageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let disk = viewModel.diskSpace {
                HStack {
                    Label(disk.volumeName, systemImage: "internaldrive.fill")
                        .font(.headline)
                    Spacer()
                    Text("\(formatBytes(disk.usedBytes)) / \(formatBytes(disk.totalBytes))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Button {
                        viewModel.refreshDiskSpace()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .help("Actualizar espacio APFS")
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.08))
                        Capsule()
                            .fill(disk.usedFraction > 0.85 ? CleanMacTheme.dangerGradient : CleanMacTheme.primaryGradient)
                            .frame(width: max(8, geo.size.width * disk.usedFraction))
                    }
                }
                .frame(height: 8)

                HStack(spacing: 14) {
                    statPill(title: "Disponible", value: formatBytes(disk.availableBytes), color: Color(red: 0.16, green: 0.78, blue: 0.56))
                    statPill(title: "Purgable", value: formatBytes(disk.purgeableBytes), color: .orange)
                    Spacer()
                }
            } else {
                Text("No se pudo leer la capacidad del volumen APFS.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(cornerRadius: 16, padding: 16)
    }

    private var cleaningHistoryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Historial (30 días)", systemImage: "clock.arrow.circlepath")
                    .font(.headline)
                Spacer()
                if let lastScan = viewModel.lastScanDate {
                    Text(lastScan, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(formatBytes(viewModel.freedLast30Days))
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(CleanMacTheme.successGradient)
                Text("recuperados")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let latest = viewModel.historyEntries.first {
                Text("Última acción: \(latest.source) (\(formatBytes(latest.freedBytes)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text("Aquí verás el espacio que vayas recuperando con cada limpieza o desinstalación.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(cornerRadius: 16, padding: 16)
    }

    private func statPill(title: String, value: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold).monospacedDigit())
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
