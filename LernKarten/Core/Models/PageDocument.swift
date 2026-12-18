import Foundation

/// Where the cursor should go after an edit: a block and a UTF-16 offset inside it.
struct BlockFocus: Equatable {
    var blockID: UUID
    var offset: Int

    /// Puts the cursor at the end of the block.
    static func end(of blockID: UUID) -> BlockFocus { BlockFocus(blockID: blockID, offset: .max) }
}

/// The blocks of one page and every editing operation on them.
/// A value type without SwiftUI or SwiftData, so the editing rules are easy to test.
struct PageDocument: Equatable {
    var blocks: [PageBlock]

    init(blocks: [PageBlock] = []) {
        self.blocks = blocks.isEmpty ? [PageBlock()] : blocks
    }

    init(content: PageContent) {
        self.init(blocks: content.blocks)
    }

    var content: PageContent { PageContent(blocks: blocks) }

    func index(of id: UUID) -> Int? {
        blocks.firstIndex { $0.id == id }
    }

    func block(withID id: UUID) -> PageBlock? {
        index(of: id).map { blocks[$0] }
    }

    // MARK: - Structure

    /// The block at `index` and the deeper-indented blocks right after it (its children).
    func subtreeRange(at index: Int) -> Range<Int> {
        let indent = blocks[index].indent
        var end = index + 1
        while end < blocks.count && blocks[end].indent > indent {
            end += 1
        }
        return index..<end
    }

    /// Blocks shown on screen: children of a collapsed toggle are hidden.
    var visibleBlocks: [PageBlock] {
        var result: [PageBlock] = []
        var hiddenBelowIndent: Int?
        for block in blocks {
            if let hiddenIndent = hiddenBelowIndent {
                if block.indent > hiddenIndent { continue }
                hiddenBelowIndent = nil
            }
            result.append(block)
            if block.kind == .toggle && block.isCollapsed {
                hiddenBelowIndent = block.indent
            }
        }
        return result
    }

    /// A visible block with what its row shows besides the block itself.
    struct VisibleRow: Identifiable, Equatable {
        let block: PageBlock
        let listNumber: Int
        let hasChildren: Bool
        var id: UUID { block.id }
    }

    /// The visible blocks with their list numbers and toggle children, worked out in one pass
    /// (calling `listNumber(of:)` and `hasChildren(_:)` per row costs O(n²) on long pages).
    var visibleRows: [VisibleRow] {
        var rows: [VisibleRow] = []
        rows.reserveCapacity(blocks.count)
        var numberAtIndent: [Int: Int] = [:]
        var hiddenBelowIndent: Int?
        for (index, block) in blocks.enumerated() {
            // A block ends the numbering of every deeper level.
            numberAtIndent = numberAtIndent.filter { $0.key <= block.indent }
            var number = 0
            if block.kind == .numberedList {
                number = (numberAtIndent[block.indent] ?? 0) + 1
                numberAtIndent[block.indent] = number
            } else {
                numberAtIndent[block.indent] = nil
            }
            if let hiddenIndent = hiddenBelowIndent {
                if block.indent > hiddenIndent { continue }
                hiddenBelowIndent = nil
            }
            let hasChildren = block.kind == .toggle && index + 1 < blocks.count && blocks[index + 1].indent > block.indent
            rows.append(VisibleRow(block: block, listNumber: number, hasChildren: hasChildren))
            if block.kind == .toggle && block.isCollapsed {
                hiddenBelowIndent = block.indent
            }
        }
        return rows
    }

    /// 1, 2, 3 … for consecutive numbered items on the same level (children in between don't break the count).
    func listNumber(of id: UUID) -> Int {
        guard let index = index(of: id) else { return 1 }
        let indent = blocks[index].indent
        var number = 1
        var cursor = index - 1
        while cursor >= 0 {
            let block = blocks[cursor]
            if block.indent > indent {
                cursor -= 1
                continue
            }
            guard block.indent == indent, block.kind == .numberedList else { break }
            number += 1
            cursor -= 1
        }
        return number
    }

    /// True when a collapsed toggle hides blocks.
    func hasChildren(_ id: UUID) -> Bool {
        guard let index = index(of: id) else { return false }
        return subtreeRange(at: index).count > 1
    }

    // MARK: - Simple changes

    mutating func setText(_ text: RichText, of id: UUID) {
        guard let index = index(of: id) else { return }
        blocks[index].text = blocks[index].kind == .code ? text.withoutStyles : text
    }

    mutating func toggleChecked(_ id: UUID) {
        guard let index = index(of: id) else { return }
        blocks[index].isChecked.toggle()
    }

    mutating func toggleCollapsed(_ id: UUID) {
        guard let index = index(of: id) else { return }
        blocks[index].isCollapsed.toggle()
    }

    mutating func setCalloutIcon(_ icon: String, of id: UUID) {
        guard let index = index(of: id) else { return }
        blocks[index].calloutIcon = icon
    }

    mutating func updateTable(of id: UUID, _ change: (inout TableContent) -> Void) {
        guard let index = index(of: id), var table = blocks[index].table else { return }
        change(&table)
        table.normalize()
        blocks[index].table = table
    }

    // MARK: - Adding and removing

    /// Inserts a new block after `id` (after its hidden children when it is a collapsed toggle), or at the end.
    @discardableResult
    mutating func insertBlock(_ kind: PageBlock.Kind = .text, after id: UUID?, text: RichText = RichText()) -> UUID {
        var block = PageBlock(kind, text: text)
        guard let id, let index = index(of: id) else {
            blocks.append(block)
            return block.id
        }
        let anchor = blocks[index]
        block.indent = anchor.indent
        let insertionIndex = anchor.kind == .toggle && anchor.isCollapsed ? subtreeRange(at: index).upperBound : index + 1
        blocks.insert(block, at: insertionIndex)
        return block.id
    }

    /// Removes the block; its children stay. Returns the block that should get the cursor.
    @discardableResult
    mutating func deleteBlock(_ id: UUID) -> BlockFocus? {
        guard let index = index(of: id) else { return nil }
        blocks.remove(at: index)
        if blocks.isEmpty {
            blocks = [PageBlock()]
            return BlockFocus(blockID: blocks[0].id, offset: 0)
        }
        let focusIndex = max(index - 1, 0)
        return blocks[focusIndex].kind.hasText ? .end(of: blocks[focusIndex].id) : nil
    }

    @discardableResult
    mutating func duplicateBlock(_ id: UUID) -> UUID? {
        guard let index = index(of: id) else { return nil }
        let range = subtreeRange(at: index)
        let copies = blocks[range].map { block -> PageBlock in
            var copy = block
            copy.id = UUID()
            return copy
        }
        blocks.insert(contentsOf: copies, at: range.upperBound)
        return copies.first?.id
    }

    // MARK: - Return and Backspace

    /// Return pressed at `offset`: splits the block in two. Returns where the cursor goes.
    @discardableResult
    mutating func splitBlock(_ id: UUID, atUTF16Offset offset: Int) -> BlockFocus? {
        guard let index = index(of: id) else { return nil }
        let block = blocks[index]
        // Return on an empty list item ends the list (first one level up).
        if block.kind.continuesOnReturn && block.text.isEmpty {
            if block.indent > 0 {
                outdent(id)
            } else {
                convert(id, to: .text)
            }
            return BlockFocus(blockID: id, offset: 0)
        }

        var newBlock = PageBlock(block.kind.continuesOnReturn ? block.kind : .text, indent: block.indent)
        let clampedOffset = min(max(offset, 0), block.text.utf16Count)

        // At the very start of a non-empty block: open an empty line above and keep the cursor where it is.
        if clampedOffset == 0 && !block.text.isEmpty {
            if !block.kind.continuesOnReturn { newBlock.kind = .text }
            blocks.insert(newBlock, at: index)
            return BlockFocus(blockID: id, offset: 0)
        }

        let (before, after) = block.text.split(atUTF16Offset: clampedOffset)
        blocks[index].text = before
        newBlock.text = after
        var insertionIndex = index + 1
        if block.kind == .toggle {
            if block.isCollapsed {
                insertionIndex = subtreeRange(at: index).upperBound
                newBlock.kind = .toggle
            } else {
                newBlock.indent = min(block.indent + 1, PageBlock.maximumIndent)
            }
        }
        blocks.insert(newBlock, at: insertionIndex)
        return BlockFocus(blockID: newBlock.id, offset: 0)
    }

    /// Backspace at the very start of a block: first turn it into text, then move it out a level,
    /// then join it with the block above.
    @discardableResult
    mutating func backspaceAtStart(of id: UUID) -> BlockFocus? {
        guard let index = index(of: id) else { return nil }
        let block = blocks[index]
        if block.kind != .text && block.kind.hasText {
            convert(id, to: .text)
            return BlockFocus(blockID: id, offset: 0)
        }
        if block.indent > 0 {
            outdent(id)
            return BlockFocus(blockID: id, offset: 0)
        }
        let visible = visibleBlocks
        guard let visibleIndex = visible.firstIndex(where: { $0.id == id }), visibleIndex > 0,
              let previousIndex = self.index(of: visible[visibleIndex - 1].id) else { return nil }
        let previous = blocks[previousIndex]
        switch previous.kind {
        case .divider:
            blocks.remove(at: previousIndex)
            return BlockFocus(blockID: id, offset: 0)
        case .table:
            guard block.text.isEmpty else { return nil }
            blocks.remove(at: index)
            return nil
        default:
            let offset = previous.text.utf16Count
            let joined = previous.text + block.text
            blocks[previousIndex].text = previous.kind == .code ? joined.withoutStyles : joined
            blocks.remove(at: index)
            return BlockFocus(blockID: previous.id, offset: offset)
        }
    }

    // MARK: - Converting

    /// Turns the block into another kind, keeping as much content as possible.
    /// Returns the block that should get the cursor.
    @discardableResult
    mutating func convert(_ id: UUID, to kind: PageBlock.Kind) -> BlockFocus? {
        guard let index = index(of: id) else { return nil }
        let block = blocks[index]
        guard block.kind != kind else { return BlockFocus.end(of: id) }

        if kind == .divider {
            // A divider has no text: keep the text in its own block above the line.
            if block.kind.hasText && !block.text.isEmpty {
                var divider = PageBlock(.divider, indent: block.indent)
                divider.indent = block.indent
                blocks.insert(divider, at: index + 1)
                let textID = insertBlock(.text, after: divider.id)
                return BlockFocus(blockID: textID, offset: 0)
            }
            blocks[index] = PageBlock(.divider, indent: block.indent)
            blocks[index].id = id
            let nextID = insertBlock(.text, after: id)
            return BlockFocus(blockID: nextID, offset: 0)
        }

        var converted = block
        converted.kind = kind
        if kind == .table {
            let lines = block.plainText.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
            var table = TableContent()
            for (row, line) in lines.prefix(table.rowCount).enumerated() {
                table[row, 0] = line
            }
            converted.table = table
            converted.text = RichText()
            blocks[index] = converted
            return nil
        }
        if block.kind == .table {
            converted.text = RichText(block.plainText)
            converted.table = nil
        }
        if kind == .code { converted.text = converted.text.withoutStyles }
        if kind == .callout && converted.calloutIcon == nil { converted.calloutIcon = PageBlock.defaultCalloutIcon }
        if kind != .todo { converted.isChecked = false }
        if kind != .toggle { converted.isCollapsed = false }
        blocks[index] = converted
        return BlockFocus.end(of: id)
    }

    /// Typing "# ", "- ", "[] " … at the start of a text block turns it into that kind.
    @discardableResult
    mutating func applyMarkdownShortcut(to id: UUID) -> BlockFocus? {
        guard let index = index(of: id), blocks[index].kind == .text else { return nil }
        let plain = blocks[index].text.plainText
        if plain == "---" {
            blocks[index].text = RichText()
            return convert(id, to: .divider)
        }
        let candidates = PageBlock.Kind.allCases
            .flatMap { kind in kind.markdownShortcuts.map { (kind, $0) } }
            .filter { $0.0 != .divider }
            .sorted { $0.1.count > $1.1.count }
        for (kind, prefix) in candidates where plain.hasPrefix(prefix) {
            blocks[index].text = blocks[index].text.droppingPrefix(utf16Count: prefix.utf16.count)
            convert(id, to: kind)
            return BlockFocus(blockID: id, offset: 0)
        }
        return nil
    }

    // MARK: - Indenting and moving

    /// Nests the block (and its children) under the block above.
    @discardableResult
    mutating func indent(_ id: UUID) -> Bool {
        guard let index = index(of: id), index > 0 else { return false }
        let maximum = min(blocks[index - 1].indent + 1, PageBlock.maximumIndent)
        guard blocks[index].indent < maximum else { return false }
        for position in subtreeRange(at: index) {
            blocks[position].indent += 1
        }
        return true
    }

    @discardableResult
    mutating func outdent(_ id: UUID) -> Bool {
        guard let index = index(of: id), blocks[index].indent > 0 else { return false }
        for position in subtreeRange(at: index) {
            blocks[position].indent -= 1
        }
        return true
    }

    /// Moves the block with its children above the previous block on the same level, or below the next one.
    @discardableResult
    mutating func moveBlock(_ id: UUID, up: Bool) -> Bool {
        guard let index = index(of: id) else { return false }
        let range = subtreeRange(at: index)
        let indent = blocks[index].indent
        if up {
            var target = index - 1
            while target >= 0 && blocks[target].indent > indent { target -= 1 }
            guard target >= 0 else { return false }
            let moving = Array(blocks[range])
            blocks.removeSubrange(range)
            blocks.insert(contentsOf: moving, at: target)
        } else {
            guard range.upperBound < blocks.count else { return false }
            let nextRange = subtreeRange(at: range.upperBound)
            let moving = Array(blocks[range])
            let destination = nextRange.upperBound - moving.count
            blocks.removeSubrange(range)
            blocks.insert(contentsOf: moving, at: destination)
        }
        return true
    }

    /// Drag and drop: moves the block with its children in front of `targetID` (or to the end).
    mutating func moveBlock(_ id: UUID, before targetID: UUID?) {
        guard id != targetID, let index = index(of: id) else { return }
        let range = subtreeRange(at: index)
        if let targetID, let targetIndex = self.index(of: targetID), range.contains(targetIndex) { return }
        let moving = Array(blocks[range])
        blocks.removeSubrange(range)
        let destination = targetID.flatMap { self.index(of: $0) } ?? blocks.count
        let newIndent = destination < blocks.count ? blocks[destination].indent : 0
        let shift = newIndent - moving[0].indent
        blocks.insert(contentsOf: moving.map { block in
            var block = block
            block.indent = min(max(block.indent + shift, 0), PageBlock.maximumIndent)
            return block
        }, at: destination)
    }

    /// The reorder list (`List.onMove`), one block at a time.
    mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { blocks[$0] }
        var remaining = blocks
        for index in source.sorted(by: >) { remaining.remove(at: index) }
        let insertion = destination - source.filter { $0 < destination }.count
        remaining.insert(contentsOf: moving, at: min(max(insertion, 0), remaining.count))
        blocks = remaining
    }

    // MARK: - Pasting

    /// Pastes several lines: the first goes into the block at `offset`, the others become blocks.
    /// Markdown such as "- ", "1. ", "# " and "| a | b |" tables is recognised.
    @discardableResult
    mutating func paste(_ string: String, into id: UUID, atUTF16Offset offset: Int) -> BlockFocus? {
        guard let index = index(of: id) else { return nil }
        let lines = string.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        guard lines.count > 1 else {
            let (before, after) = blocks[index].text.split(atUTF16Offset: offset)
            blocks[index].text = before + RichText(string) + after
            return BlockFocus(blockID: id, offset: offset + string.utf16.count)
        }
        let (before, after) = blocks[index].text.split(atUTF16Offset: offset)
        blocks[index].text = before + RichText(lines[0])
        var parsed = Self.blocks(fromMarkdownLines: Array(lines.dropFirst()))
        if parsed.isEmpty { parsed = [PageBlock()] }
        let baseIndent = blocks[index].indent
        for position in parsed.indices {
            parsed[position].indent = min(parsed[position].indent + baseIndent, PageBlock.maximumIndent)
        }
        var last = parsed.count - 1
        if !parsed[last].kind.hasText {
            parsed.append(PageBlock(.text, indent: baseIndent))
            last += 1
        }
        let cursor = parsed[last].text.utf16Count
        parsed[last].text = parsed[last].text + after
        blocks.insert(contentsOf: parsed, at: index + 1)
        return BlockFocus(blockID: parsed[last].id, offset: cursor)
    }

    /// Turns lines of plain text / simple Markdown into blocks.
    static func blocks(fromMarkdownLines lines: [String]) -> [PageBlock] {
        var result: [PageBlock] = []
        var pendingTableRows: [[String]] = []
        var isInCode = false

        func flushTable() {
            guard !pendingTableRows.isEmpty else { return }
            var block = PageBlock(.table)
            block.table = TableContent(rows: pendingTableRows, hasHeaderRow: pendingTableRows.count > 1)
            result.append(block)
            pendingTableRows = []
        }

        for rawLine in lines {
            if isInCode {
                if rawLine.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    isInCode = false
                } else if let last = result.indices.last {
                    let existing = result[last].text.plainText
                    result[last].text = RichText(existing.isEmpty ? rawLine : existing + "\n" + rawLine)
                }
                continue
            }
            let indent = Self.leadingIndent(of: rawLine)
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("|") && line.hasSuffix("|") && line.count > 1 {
                let cells = line.dropFirst().dropLast().split(separator: "|", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                let isSeparator = cells.allSatisfy { cell in !cell.isEmpty && cell.allSatisfy { "-: ".contains($0) } }
                if !isSeparator { pendingTableRows.append(cells) }
                continue
            }
            flushTable()
            if line.hasPrefix("```") {
                result.append(PageBlock(.code))
                isInCode = true
                continue
            }
            result.append(Self.block(fromMarkdownLine: line, indent: indent))
        }
        flushTable()
        return result
    }

    private static func leadingIndent(of line: String) -> Int {
        var spaces = 0
        for character in line {
            if character == "\t" { spaces += 4 } else if character == " " { spaces += 1 } else { break }
        }
        return min(spaces / 2, PageBlock.maximumIndent)
    }

    private static func block(fromMarkdownLine line: String, indent: Int) -> PageBlock {
        if line == "---" || line == "***" { return PageBlock(.divider, indent: indent) }
        let prefixes: [(String, PageBlock.Kind, Bool)] = [
            ("### ", .heading3, false), ("## ", .heading2, false), ("# ", .heading1, false),
            ("- [ ] ", .todo, false), ("- [x] ", .todo, true), ("- [X] ", .todo, true), ("[] ", .todo, false),
            ("- ", .bulletedList, false), ("* ", .bulletedList, false), ("• ", .bulletedList, false),
            ("> ", .quote, false),
        ]
        for (prefix, kind, isChecked) in prefixes where line.hasPrefix(prefix) {
            return PageBlock(kind, text: RichText(String(line.dropFirst(prefix.count))), indent: indent, isChecked: isChecked)
        }
        if let match = line.firstMatch(of: #/^\d+[.)] /#) {
            return PageBlock(.numberedList, text: RichText(String(line[match.range.upperBound...])), indent: indent)
        }
        return PageBlock(.text, text: RichText(line), indent: indent)
    }

    // MARK: - Export

    /// The page as Markdown (inline styles included), e.g. to share or copy.
    var markdown: String {
        var lines: [String] = []
        for block in blocks {
            let prefix = String(repeating: "  ", count: block.indent)
            let text = Self.markdown(for: block.text, isCode: block.kind == .code)
            switch block.kind {
            case .text: lines.append(prefix + text)
            case .heading1: lines.append("# " + text)
            case .heading2: lines.append("## " + text)
            case .heading3: lines.append("### " + text)
            case .bulletedList, .toggle: lines.append(prefix + "- " + text)
            case .numberedList: lines.append(prefix + "\(listNumber(of: block.id)). " + text)
            case .todo: lines.append(prefix + (block.isChecked ? "- [x] " : "- [ ] ") + text)
            case .quote: lines.append(prefix + "> " + text)
            case .callout: lines.append(prefix + "> " + (block.calloutIcon.map { $0 + " " } ?? "") + text)
            case .divider: lines.append("---")
            case .code: lines.append("```\n" + block.text.plainText + "\n```")
            case .table:
                guard let table = block.table else { continue }
                for (row, cells) in table.rows.enumerated() {
                    lines.append("| " + cells.map { $0.replacingOccurrences(of: "|", with: "\\|") }.joined(separator: " | ") + " |")
                    if row == 0 {
                        lines.append("|" + Array(repeating: " --- |", count: cells.count).joined())
                    }
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func markdown(for text: RichText, isCode: Bool) -> String {
        guard !isCode else { return text.plainText }
        return text.runs.map { run in
            var value = run.text
            if run.isCode { value = "`\(value)`" }
            if run.isBold { value = "**\(value)**" }
            if run.isItalic { value = "*\(value)*" }
            if run.isStrikethrough { value = "~~\(value)~~" }
            if let link = run.link { value = "[\(value)](\(link))" }
            return value
        }.joined()
    }

    /// Plain text of every block, for search and previews.
    var plainText: String {
        blocks.map(\.plainText).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
