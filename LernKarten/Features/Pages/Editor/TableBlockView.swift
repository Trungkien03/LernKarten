import SwiftUI

/// A simple grid of text cells (e.g. a conjugation table) with menus to add and remove rows and columns.
struct TableBlockView: View {
    let blockID: UUID
    let table: TableContent
    let controller: PageEditorController

    private static let minimumCellWidth: CGFloat = 110

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            ScrollView(.horizontal, showsIndicators: true) {
                Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                    ForEach(0..<table.rowCount, id: \.self) { row in
                        GridRow {
                            ForEach(0..<table.columnCount, id: \.self) { column in
                                cell(row: row, column: column)
                            }
                        }
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.35)))
                .padding(1)
            }
            HStack(spacing: Spacing.medium) {
                Button("table.action.addRow", systemImage: "plus") {
                    update { $0.insertRow(at: $0.rowCount) }
                }
                Button("table.action.addColumn", systemImage: "plus") {
                    update { $0.insertColumn(at: $0.columnCount) }
                }
                Menu {
                    Toggle("table.options.headerRow", isOn: Binding(
                        get: { table.hasHeaderRow },
                        set: { value in update { $0.hasHeaderRow = value } }
                    ))
                    Toggle("table.options.headerColumn", isOn: Binding(
                        get: { table.hasHeaderColumn },
                        set: { value in update { $0.hasHeaderColumn = value } }
                    ))
                } label: {
                    Label("table.options", systemImage: "tablecells")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .font(.caption)
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
        }
    }

    private func isHeader(row: Int, column: Int) -> Bool {
        (table.hasHeaderRow && row == 0) || (table.hasHeaderColumn && column == 0)
    }

    private func cell(row: Int, column: Int) -> some View {
        TableCellField(value: table[row, column]) { value in
            update { $0[row, column] = value }
        }
        .font(isHeader(row: row, column: column) ? .body.weight(.semibold) : .body)
        .padding(.horizontal, Spacing.xSmall)
        .padding(.vertical, 6)
        .frame(minWidth: Self.minimumCellWidth, maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .background(isHeader(row: row, column: column) ? Color.secondary.opacity(0.1) : Color.clear)
        .overlay(Rectangle().stroke(Color.secondary.opacity(0.25), lineWidth: 0.5))
        .contextMenu {
            Button("table.action.insertRowAbove", systemImage: "arrow.up") { update { $0.insertRow(at: row) } }
            Button("table.action.insertRowBelow", systemImage: "arrow.down") { update { $0.insertRow(at: row + 1) } }
            Button("table.action.insertColumnLeft", systemImage: "arrow.left") { update { $0.insertColumn(at: column) } }
            Button("table.action.insertColumnRight", systemImage: "arrow.right") { update { $0.insertColumn(at: column + 1) } }
            Divider()
            Button("table.action.deleteRow", systemImage: "trash", role: .destructive) { update { $0.removeRow(at: row) } }
                .disabled(table.rowCount <= 1)
            Button("table.action.deleteColumn", systemImage: "trash", role: .destructive) { update { $0.removeColumn(at: column) } }
                .disabled(table.columnCount <= 1)
        }
    }

    private func update(_ change: @escaping (inout TableContent) -> Void) {
        controller.perform { document -> BlockFocus? in
            document.updateTable(of: blockID, change)
            return nil
        }
    }
}

/// One table cell. It shows plain text and becomes a text field only while it is being edited:
/// a page can hold hundreds of cells, and a text field for each makes scrolling stutter.
/// While editing it keeps its own text, so fast typing isn't overwritten by an older copy of the table.
private struct TableCellField: View {
    let value: String
    let onChange: (String) -> Void

    @State private var isEditing = false
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        if isEditing {
            TextField(text: $text, axis: .vertical) {
                EmptyView()
            }
            .textFieldStyle(.plain)
            .focused($isFocused)
            .onAppear {
                text = value
                Task { @MainActor in isFocused = true }
            }
            .onChange(of: value) { _, newValue in
                if !isFocused, newValue != text { text = newValue }
            }
            .onChange(of: text) { _, newText in
                if newText != value { onChange(newText) }
            }
            .onChange(of: isFocused) { _, focused in
                if !focused { isEditing = false }
            }
        } else {
            Text(value)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { isEditing = true }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(Text("table.cell.editHint"))
        }
    }
}
