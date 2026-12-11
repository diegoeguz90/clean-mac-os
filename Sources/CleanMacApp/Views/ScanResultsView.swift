import SwiftUI
import AppKit
import CleanMacCore

struct ScanResultsView: View {
    @Bindable var viewModel: MainViewModel
    @State private var searchText: String = ""

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.scanResults.isEmpty {
                ContentUnavailableView(
                    "Sin resultados de diagnóstico",
                    systemImage: "checklist",
                    description: Text("Ejecuta un escaneo para revisar archivos, cachés y snapshots con checkboxes granulares.")
                )
            } else {
                List {
                    ForEach(filteredResults) { categoryNode in
                        FileNodeTreeRow(
                            node: categoryNode,
                            searchText: searchText,
                            onToggle: { id in viewModel.toggleNodeSelection(id: id) }
                        )
                    }
                }
                .searchable(text: $searchText, prompt: "Filtrar por nombre o ruta...")
            }

            Divider()

            bottomActionBar
        }
    }

    private var filteredResults: [FileNode] {
        guard !searchText.isEmpty else { return viewModel.scanResults }
        let query = searchText.lowercased()
        return viewModel.scanResults.filter { node in
            node.name.lowercased().contains(query) ||
            node.children.contains { childMatches($0, query: query) }
        }
    }

    private func childMatches(_ node: FileNode, query: String) -> Bool {
        if node.name.lowercased().contains(query) || node.path.lowercased().contains(query) {
            return true
        }
        return node.children.contains { childMatches($0, query: query) }
    }

    private var bottomActionBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Espacio seleccionado para liberar: \(ByteCountFormatter.string(fromByteCount: viewModel.totalSelectedBytes, countStyle: .file))")
                    .font(.headline.monospacedDigit())
                Text("\(viewModel.totalSelectedItems) elementos marcados (categorías sensibles desmarcadas por defecto)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Revisar y Limpiar (Dry Run)...") {
                viewModel.prepareDryRun()
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.totalSelectedItems == 0 || viewModel.isCleaning)
        }
        .padding(16)
        .background(.bar)
    }
}

private struct FileNodeTreeRow: View {
    let node: FileNode
    let searchText: String
    let onToggle: (UUID) -> Void
    @State private var isExpanded: Bool = false

    var body: some View {
        if node.children.isEmpty {
            rowContent
        } else {
            DisclosureGroup(isExpanded: $isExpanded) {
                ForEach(visibleChildren) { child in
                    FileNodeTreeRow(node: child, searchText: searchText, onToggle: onToggle)
                }
            } label: {
                rowContent
            }
        }
    }

    private var visibleChildren: [FileNode] {
        guard !searchText.isEmpty else { return node.children }
        let q = searchText.lowercased()
        return node.children.filter {
            $0.name.lowercased().contains(q) || $0.path.lowercased().contains(q) || !$0.children.isEmpty
        }
    }

    private var rowContent: some View {
        HStack(spacing: 10) {
            Button {
                onToggle(node.id)
            } label: {
                Image(systemName: checkboxSymbol)
                    .foregroundStyle(node.isSelected || node.isPartiallySelected ? Color.accentColor : Color.secondary)
                    .font(.title3)
            }
            .buttonStyle(.plain)

            Image(systemName: iconName)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 1) {
                Text(node.name)
                    .font(.body)
                    .lineLimit(1)
                if !node.path.isEmpty && !node.isSnapshot {
                    Text(node.path)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer()

            if node.category.isSensitive && node.children.isEmpty && !node.isSelected {
                Text("Protegido")
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.orange.opacity(0.15), in: Capsule())
                    .foregroundStyle(.orange)
            }

            if !node.isSnapshot {
                Text(ByteCountFormatter.string(fromByteCount: node.sizeBytes, countStyle: .file))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if !node.isSnapshot && !node.path.isEmpty {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: node.path)])
                } label: {
                    Image(systemName: "arrow.right.circle")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Mostrar en Finder")
            }
        }
        .padding(.vertical, 2)
    }

    private var checkboxSymbol: String {
        if node.isPartiallySelected { return "minus.square.fill" }
        return node.isSelected ? "checkmark.square.fill" : "square"
    }

    private var iconName: String {
        if node.isSnapshot { return "clock.arrow.circlepath" }
        return node.isDirectory ? "folder.fill" : "doc.fill"
    }
}
