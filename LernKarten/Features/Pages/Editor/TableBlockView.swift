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
                Button("Thêm hàng", systemImage: "plus") {
                    update { $0.insertRow(at: $0.rowCount) }
                }
                Button("Thêm cột", systemImage: "plus") {
                    update { $0.insertColumn(at: $0.columnCount) }
                }
                Menu {
                    Toggle("Hàng tiêu đề", isOn: Binding(
                        get: { table.hasHeaderRow },
                        set: { value in update { $0.hasHeaderRow = value } }
                    ))
                    Toggle("Cột tiêu đề", isOn: Binding(
                        get: { table.hasHeaderColumn },
                        set: { value in update { $0.hasHeaderColumn = value } }
                    ))
                } label: {
                    Label("Tùy chọn bảng", systemImage: "tablecells")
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
            Button("Chèn hàng phía trên", systemImage: "arrow.up") { update { $0.insertRow(at: row) } }
            Button("Chèn hàng phía dưới", systemImage: "arrow.down") { update { $0.insertRow(at: row + 1) } }
            Button("Chèn cột bên trái", systemImage: "arrow.left") { update { $0.insertColumn(at: column) } }
            Button("Chèn cột bên phải", systemImage: "arrow.right") { update { $0.insertColumn(at: column + 1) } }
            Divider()
            Button("Xóa hàng", systemImage: "trash", role: .destructive) { update { $0.removeRow(at: row) } }
                .disabled(table.rowCount <= 1)
            Button("Xóa cột", systemImage: "trash", role: .destructive) { update { $0.removeColumn(at: column) } }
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

/// One table cell. It keeps its own text while it is being edited, so fast typing isn't
/// overwritten by an older copy of the table before the page redraws.
private struct TableCellField: View {
    let value: String
    let onChange: (String) -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(text: $text, axis: .vertical) {
            EmptyView()
        }
        .textFieldStyle(.plain)
        .focused($isFocused)
        .onAppear { text = value }
        .onChange(of: value) { _, newValue in
            if !isFocused, newValue != text { text = newValue }
        }
        .onChange(of: text) { _, newText in
            if newText != value { onChange(newText) }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused, text != value { text = value }
        }
    }
}
