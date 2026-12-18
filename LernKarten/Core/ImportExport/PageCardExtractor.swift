import Foundation

/// Turns tables and lists on a page into term / definition pairs for flashcards.
///
/// - Table: the first column is the term, the other columns the definition. With a header row and
///   more than two columns each value is labelled, e.g. "sein: bin · haben: habe".
/// - List item or line of text: split at the first " — ", " – ", " - ", " = ", ": " or tab.
enum PageCardExtractor {
    static let lineSeparators = [" — ", " – ", " - ", " = ", ": ", "\t"]

    static func cards(from table: TableContent) -> [ParsedCard] {
        guard table.columnCount >= 2 else { return [] }
        let header = table.hasHeaderRow ? table.rows.first : nil
        let bodyRows = table.hasHeaderRow ? Array(table.rows.dropFirst()) : table.rows
        return bodyRows.compactMap { row in
            let term = row.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let values = row.dropFirst().enumerated().compactMap { offset, cell -> String? in
                let value = cell.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else { return nil }
                let label = header.map { $0[offset + 1].trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
                return row.count > 2 && !label.isEmpty ? "\(label): \(value)" : value
            }
            guard !term.isEmpty, !values.isEmpty else { return nil }
            return ParsedCard(term: term, definition: values.joined(separator: " · "))
        }
    }

    static func card(fromLine line: String) -> ParsedCard? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in lineSeparators {
            guard let range = trimmed.range(of: separator) else { continue }
            let term = trimmed[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            let definition = trimmed[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, !definition.isEmpty else { continue }
            return ParsedCard(term: term, definition: definition)
        }
        return nil
    }

    /// Cards from the given blocks: tables, and list items / text lines with a separator.
    static func cards(from blocks: [PageBlock]) -> [ParsedCard] {
        var result: [ParsedCard] = []
        for block in blocks {
            switch block.kind {
            case .table:
                if let table = block.table { result += cards(from: table) }
            case .text, .bulletedList, .numberedList, .todo, .toggle:
                if let card = card(fromLine: block.text.plainText) { result.append(card) }
            default:
                continue
            }
        }
        var seen = Set<ParsedCard>()
        return result.filter { seen.insert($0).inserted }
    }

    /// The table itself, or the run of list items of the same kind around the block.
    static func blocksForCards(around id: UUID, in document: PageDocument) -> [PageBlock] {
        guard let index = document.index(of: id) else { return [] }
        let block = document.blocks[index]
        guard block.kind.isListItem else { return [block] }
        var start = index
        while start > 0 && document.blocks[start - 1].kind == block.kind { start -= 1 }
        var end = index
        while end + 1 < document.blocks.count && document.blocks[end + 1].kind == block.kind { end += 1 }
        return Array(document.blocks[start...end])
    }
}
