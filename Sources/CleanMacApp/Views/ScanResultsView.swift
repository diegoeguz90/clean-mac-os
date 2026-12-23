import SwiftUI
import AppKit
import CleanMacCore

struct GranularFileTreeView: View {
    @Bindable var viewModel: MainViewModel
    var categoryFilter: ScanCategory?
    @Binding var searchText: String

    var body: some View {
        VStack(spacing: 0) {
            // Search & info bar
            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Filtrar por nombre o ruta...", text: $searchText)
                        .textFieldStyle(.plain)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                Spacer()

                Text("\(viewModel.totalSelectedItems) elementos marcados")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if filteredResults.isEmpty {
                ContentUnavailableView(
                    "Sin coincidencias",
                    systemImage: "magnifyingglass",
                    description: Text("No hay elementos que coincidan con el filtro actual.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(filteredResults) { categoryNode in
                        FileNodeTreeRow(
                            node: categoryNode,
                            searchText: searchText,
                            autoExpand: categoryFilter != nil || !searchText.isEmpty,
                            onToggle: { id in viewModel.toggleNodeSelection(id: id) }
                        )
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }

            Divider()

            // Sticky compact footer
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "shield.lefthalf.filled")
                        .foregroundStyle(.secondary)
                    Text("Categorías sensibles desmarcadas por defecto · Se enviará a la Papelera en Dry Run")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("Seleccionado: \(ByteCountFormatter.string(fromByteCount: viewModel.totalSelectedBytes, countStyle: .file))")
                    .font(.callout.weight(.semibold).monospacedDigit())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.02))
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, y: 4)
    }

    private var filteredResults: [FileNode] {
        let base: [FileNode]
        if let categoryFilter {
            base = viewModel.scanResults.filter { $0.category == categoryFilter }
        } else {
            base = viewModel.scanResults
        }

        guard !searchText.isEmpty else { return base }
        let query = searchText.lowercased()
        return base.filter { node in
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
}

private struct FileNodeTreeRow: View {
    let node: FileNode
    let searchText: String
    let autoExpand: Bool
    let onToggle: (UUID) -> Void
    @State private var isExpanded: Bool = false

    var body: some View {
        if node.children.isEmpty {
            rowContent
        } else {
            DisclosureGroup(isExpanded: $isExpanded) {
                ForEach(visibleChildren) { child in
                    FileNodeTreeRow(
                        node: child,
                        searchText: searchText,
                        autoExpand: false,
                        onToggle: onToggle
                    )
                }
            } label: {
                rowContent
            }
            .onAppear {
                if autoExpand {
                    isExpanded = true
                }
            }
            .onChange(of: autoExpand) { _, newValue in
                if newValue {
                    isExpanded = true
                }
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
                    .foregroundStyle(
                        node.isSelected || node.isPartiallySelected
                            ? CleanMacTheme.categoryColor(node.category)
                            : Color.secondary.opacity(0.6)
                    )
                    .font(.system(size: 17))
            }
            .buttonStyle(.plain)

            Image(systemName: iconName)
                .foregroundStyle(node.children.isEmpty ? Color.secondary : CleanMacTheme.categoryColor(node.category))
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 1) {
                Text(node.name)
                    .font(node.children.isEmpty ? .body : .body.weight(.semibold))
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
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.orange.opacity(0.14), in: Capsule())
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
        .padding(.vertical, 3)
    }

    private var checkboxSymbol: String {
        if node.isPartiallySelected { return "minus.square.fill" }
        return node.isSelected ? "checkmark.square.fill" : "square"
    }

    private var iconName: String {
        if node.isSnapshot { return "clock.arrow.circlepath" }
        if !node.children.isEmpty && node.path.isEmpty { return node.category.sfSymbol }
        return node.isDirectory ? "folder.fill" : "doc.fill"
    }
}
