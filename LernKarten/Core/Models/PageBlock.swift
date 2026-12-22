import Foundation

/// One block of a page: a paragraph, heading, list item, table, …
///
/// Nesting is a flat list with an indent level (like an outline): a block belongs to the closest
/// block above it with a smaller indent. A collapsed toggle hides the deeper blocks right after it.
struct PageBlock: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case text
        case heading1
        case heading2
        case heading3
        case bulletedList
        case numberedList
        case todo
        case toggle
        case quote
        case callout
        case divider
        case code
        case table

        var id: String { rawValue }

        /// Blocks edited as a line of text (everything except divider and table).
        var hasText: Bool { self != .divider && self != .table }

        /// Return in these blocks starts another block of the same kind.
        var continuesOnReturn: Bool {
            switch self {
            case .bulletedList, .numberedList, .todo: true
            default: false
            }
        }

        var isListItem: Bool {
            switch self {
            case .bulletedList, .numberedList, .todo: true
            default: false
            }
        }

        var isHeading: Bool { self == .heading1 || self == .heading2 || self == .heading3 }

        var title: String {
            switch self {
            case .text: String(localized: "block.kind.text", bundle: .appLanguage)
            case .heading1: String(localized: "block.kind.heading1", bundle: .appLanguage)
            case .heading2: String(localized: "block.kind.heading2", bundle: .appLanguage)
            case .heading3: String(localized: "block.kind.heading3", bundle: .appLanguage)
            case .bulletedList: String(localized: "block.kind.bulletedList", bundle: .appLanguage)
            case .numberedList: String(localized: "block.kind.numberedList", bundle: .appLanguage)
            case .todo: String(localized: "block.kind.todo", bundle: .appLanguage)
            case .toggle: String(localized: "block.kind.toggle", bundle: .appLanguage)
            case .quote: String(localized: "block.kind.quote", bundle: .appLanguage)
            case .callout: String(localized: "block.kind.callout", bundle: .appLanguage)
            case .divider: String(localized: "block.kind.divider", bundle: .appLanguage)
            case .code: String(localized: "block.kind.code", bundle: .appLanguage)
            case .table: String(localized: "block.kind.table", bundle: .appLanguage)
            }
        }

        var systemImage: String {
            switch self {
            case .text: "text.alignleft"
            case .heading1: "textformat.size.larger"
            case .heading2: "textformat.size"
            case .heading3: "textformat.size.smaller"
            case .bulletedList: "list.bullet"
            case .numberedList: "list.number"
            case .todo: "checkmark.square"
            case .toggle: "chevron.right.square"
            case .quote: "text.quote"
            case .callout: "exclamationmark.bubble"
            case .divider: "minus"
            case .code: "chevron.left.forwardslash.chevron.right"
            case .table: "tablecells"
            }
        }

        /// The Markdown-style prefix typed at the start of a text block to turn it into this kind.
        var markdownShortcuts: [String] {
            switch self {
            case .heading1: ["# "]
            case .heading2: ["## "]
            case .heading3: ["### "]
            case .bulletedList: ["- ", "* ", "• "]
            case .numberedList: ["1. ", "1) "]
            case .todo: ["[] ", "[ ] "]
            case .toggle: ["> "]
            case .quote: ["\" ", "| "]
            case .divider: ["---"]
            case .code: ["```"]
            default: []
            }
        }
    }

    var id = UUID()
    var kind: Kind
    var text: RichText
    var indent = 0
    var isChecked = false
    var isCollapsed = false
    var calloutIcon: String?
    var table: TableContent?

    init(_ kind: Kind = .text, text: RichText = RichText(), indent: Int = 0, isChecked: Bool = false) {
        self.kind = kind
        self.text = text
        self.indent = indent
        self.isChecked = isChecked
        if kind == .table { table = TableContent() }
        if kind == .callout { calloutIcon = Self.defaultCalloutIcon }
    }

    static let maximumIndent = 6
    static let defaultCalloutIcon = "💡"

    private enum CodingKeys: String, CodingKey {
        case id, kind, text, indent, checked, collapsed, icon, table
    }

    /// Unknown kinds (written by a newer version) open as text, so nothing is lost.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let kindRawValue = try container.decodeIfPresent(String.self, forKey: .kind) ?? Kind.text.rawValue
        kind = Kind(rawValue: kindRawValue) ?? .text
        text = try container.decodeIfPresent(RichText.self, forKey: .text) ?? RichText()
        indent = try container.decodeIfPresent(Int.self, forKey: .indent) ?? 0
        isChecked = try container.decodeIfPresent(Bool.self, forKey: .checked) ?? false
        isCollapsed = try container.decodeIfPresent(Bool.self, forKey: .collapsed) ?? false
        calloutIcon = try container.decodeIfPresent(String.self, forKey: .icon)
        table = try container.decodeIfPresent(TableContent.self, forKey: .table)
        if kind == .table && table == nil { table = TableContent() }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(kind.rawValue, forKey: .kind)
        if !text.isEmpty { try container.encode(text, forKey: .text) }
        if indent != 0 { try container.encode(indent, forKey: .indent) }
        if isChecked { try container.encode(true, forKey: .checked) }
        if isCollapsed { try container.encode(true, forKey: .collapsed) }
        try container.encodeIfPresent(calloutIcon, forKey: .icon)
        try container.encodeIfPresent(table, forKey: .table)
    }

    /// Text shown in search results and used when converting the block to other kinds.
    var plainText: String {
        if kind == .table, let table {
            return table.rows.map { $0.joined(separator: " | ") }.joined(separator: "\n")
        }
        return text.plainText
    }
}

/// A simple grid of plain-text cells, e.g. a conjugation table.
struct TableContent: Codable, Equatable {
    var rows: [[String]]
    var hasHeaderRow: Bool
    var hasHeaderColumn: Bool

    init(rows: [[String]] = [["", ""], ["", ""], ["", ""]], hasHeaderRow: Bool = true, hasHeaderColumn: Bool = false) {
        self.rows = rows.isEmpty ? [[""]] : rows
        self.hasHeaderRow = hasHeaderRow
        self.hasHeaderColumn = hasHeaderColumn
        normalize()
    }

    private enum CodingKeys: String, CodingKey { case rows, headerRow, headerColumn }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            rows: try container.decodeIfPresent([[String]].self, forKey: .rows) ?? [[""]],
            hasHeaderRow: try container.decodeIfPresent(Bool.self, forKey: .headerRow) ?? false,
            hasHeaderColumn: try container.decodeIfPresent(Bool.self, forKey: .headerColumn) ?? false
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(rows, forKey: .rows)
        try container.encode(hasHeaderRow, forKey: .headerRow)
        try container.encode(hasHeaderColumn, forKey: .headerColumn)
    }

    var rowCount: Int { rows.count }
    var columnCount: Int { rows.map(\.count).max() ?? 0 }

    /// Every row gets the same number of cells.
    mutating func normalize() {
        let width = max(columnCount, 1)
        rows = rows.map { $0 + Array(repeating: "", count: width - $0.count) }
    }

    subscript(row: Int, column: Int) -> String {
        get { rows.indices.contains(row) && rows[row].indices.contains(column) ? rows[row][column] : "" }
        set {
            guard rows.indices.contains(row), rows[row].indices.contains(column) else { return }
            rows[row][column] = newValue
        }
    }

    mutating func insertRow(at index: Int) {
        rows.insert(Array(repeating: "", count: max(columnCount, 1)), at: min(max(index, 0), rows.count))
    }

    mutating func insertColumn(at index: Int) {
        for row in rows.indices {
            rows[row].insert("", at: min(max(index, 0), rows[row].count))
        }
    }

    mutating func removeRow(at index: Int) {
        guard rows.count > 1, rows.indices.contains(index) else { return }
        rows.remove(at: index)
    }

    mutating func removeColumn(at index: Int) {
        guard columnCount > 1, index >= 0, index < columnCount else { return }
        for row in rows.indices { rows[row].remove(at: index) }
    }
}

/// What is stored in `NotePage.contentData`.
struct PageContent: Codable, Equatable {
    static let currentVersion = 1

    var version = PageContent.currentVersion
    var blocks: [PageBlock]

    static func decode(_ data: Data) -> PageContent {
        guard !data.isEmpty, let content = try? JSONDecoder().decode(PageContent.self, from: data) else {
            return PageContent(blocks: [])
        }
        return content
    }

    func encoded() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(self)) ?? Data()
    }
}
