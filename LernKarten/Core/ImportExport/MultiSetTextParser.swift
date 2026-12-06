import Foundation

/// Cards for one study set found in imported text.
struct ParsedStudySet: Equatable {
    /// Title from a `# Title` line; `nil` for cards written before the first title line.
    var title: String?
    var cards: [ParsedCard]
}

/// Splits imported text into several study sets.
///
/// A line that starts with `#` begins a new set and gives its title, for example:
///
///     # Lektion 1
///     der Hund	con chó
///     die Katze	con mèo
///     # Lektion 2
///     das Haus	ngôi nhà
///
/// Text without any title line gives a single set with `title == nil`.
enum MultiSetTextParser {
    static func parse(_ rawText: String, separators: CardSeparators) -> [ParsedStudySet] {
        parse(rawText, termSeparator: separators.termSeparator, cardSeparator: separators.cardSeparator)
    }

    static func parse(_ rawText: String, termSeparator: String, cardSeparator: String) -> [ParsedStudySet] {
        let lines = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var blocks: [(title: String?, lines: [String])] = [(nil, [])]
        for line in lines {
            if let title = title(inHeaderLine: line) {
                blocks.append((title, []))
            } else {
                blocks[blocks.count - 1].lines.append(line)
            }
        }

        return blocks.compactMap { block in
            let cards = CardTextParser.parse(
                block.lines.joined(separator: "\n"),
                termSeparator: termSeparator,
                cardSeparator: cardSeparator
            )
            // An untitled block with no cards is just blank space before the first title.
            if cards.isEmpty && block.title == nil { return nil }
            return ParsedStudySet(title: block.title, cards: cards)
        }
        .filter { !$0.cards.isEmpty }
    }

    /// `"# Lektion 1"` → `"Lektion 1"`. One to three `#` marks are accepted, as in Markdown headings.
    static func title(inHeaderLine line: String) -> String? {
        let trimmedLine = line.trimmingCharacters(in: .whitespaces)
        guard trimmedLine.hasPrefix("#") else { return nil }
        let marks = trimmedLine.prefix { $0 == "#" }
        guard marks.count <= 3 else { return nil }
        let title = trimmedLine.dropFirst(marks.count).trimmingCharacters(in: .whitespaces)
        return title.isEmpty ? nil : title
    }

    /// Builds text with one `# title` section per file, used when several files are picked at once.
    static func combine(_ sections: [(title: String, text: String)]) -> String {
        sections
            .map { section in "# \(section.title)\n\(section.text.trimmingCharacters(in: .whitespacesAndNewlines))" }
            .joined(separator: "\n\n")
    }
}
