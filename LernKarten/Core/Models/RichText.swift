import Foundation

/// A piece of text with one set of inline styles. Only styles that are on are written to JSON.
struct TextRun: Codable, Equatable, Hashable {
    var text: String
    var isBold = false
    var isItalic = false
    var isUnderlined = false
    var isStrikethrough = false
    var isCode = false
    var link: String?

    init(
        _ text: String,
        isBold: Bool = false,
        isItalic: Bool = false,
        isUnderlined: Bool = false,
        isStrikethrough: Bool = false,
        isCode: Bool = false,
        link: String? = nil
    ) {
        self.text = text
        self.isBold = isBold
        self.isItalic = isItalic
        self.isUnderlined = isUnderlined
        self.isStrikethrough = isStrikethrough
        self.isCode = isCode
        self.link = link
    }

    /// Same styles, any text.
    func hasSameStyle(as other: TextRun) -> Bool {
        isBold == other.isBold && isItalic == other.isItalic && isUnderlined == other.isUnderlined
            && isStrikethrough == other.isStrikethrough && isCode == other.isCode && link == other.link
    }

    func withText(_ text: String) -> TextRun {
        var run = self
        run.text = text
        return run
    }

    private enum CodingKeys: String, CodingKey {
        case text, bold, italic, underline, strike, code, link
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        isBold = try container.decodeIfPresent(Bool.self, forKey: .bold) ?? false
        isItalic = try container.decodeIfPresent(Bool.self, forKey: .italic) ?? false
        isUnderlined = try container.decodeIfPresent(Bool.self, forKey: .underline) ?? false
        isStrikethrough = try container.decodeIfPresent(Bool.self, forKey: .strike) ?? false
        isCode = try container.decodeIfPresent(Bool.self, forKey: .code) ?? false
        link = try container.decodeIfPresent(String.self, forKey: .link)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(text, forKey: .text)
        if isBold { try container.encode(true, forKey: .bold) }
        if isItalic { try container.encode(true, forKey: .italic) }
        if isUnderlined { try container.encode(true, forKey: .underline) }
        if isStrikethrough { try container.encode(true, forKey: .strike) }
        if isCode { try container.encode(true, forKey: .code) }
        try container.encodeIfPresent(link, forKey: .link)
    }
}

/// Text with inline formatting, stored as runs. Encoded as a plain JSON array of runs.
struct RichText: Codable, Equatable, Hashable, ExpressibleByStringLiteral {
    private(set) var runs: [TextRun]

    init(runs: [TextRun]) {
        self.runs = Self.normalized(runs)
    }

    init(_ plainText: String = "") {
        self.init(runs: [TextRun(plainText)])
    }

    init(stringLiteral value: String) {
        self.init(value)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(runs: try container.decode([TextRun].self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(runs)
    }

    var plainText: String { runs.map(\.text).joined() }
    var isEmpty: Bool { runs.isEmpty }
    /// Length in UTF-16 code units, the unit text views use for cursor positions.
    var utf16Count: Int { runs.reduce(0) { $0 + $1.text.utf16.count } }

    /// Joins neighbouring runs with the same styles and drops empty runs.
    static func normalized(_ runs: [TextRun]) -> [TextRun] {
        var result: [TextRun] = []
        for run in runs where !run.text.isEmpty {
            if let last = result.last, last.hasSameStyle(as: run) {
                result[result.count - 1].text += run.text
            } else {
                result.append(run)
            }
        }
        return result
    }

    /// Splits at a UTF-16 offset: the text before and the text after it.
    func split(atUTF16Offset offset: Int) -> (RichText, RichText) {
        var before: [TextRun] = []
        var after: [TextRun] = []
        var position = 0
        for run in runs {
            let length = run.text.utf16.count
            if position + length <= offset {
                before.append(run)
            } else if position >= offset {
                after.append(run)
            } else {
                let utf16 = Array(run.text.utf16)
                let cut = offset - position
                before.append(run.withText(String(decoding: utf16[..<cut], as: UTF16.self)))
                after.append(run.withText(String(decoding: utf16[cut...], as: UTF16.self)))
            }
            position += length
        }
        return (RichText(runs: before), RichText(runs: after))
    }

    static func + (lhs: RichText, rhs: RichText) -> RichText {
        RichText(runs: lhs.runs + rhs.runs)
    }

    /// Removes the first `count` UTF-16 units, e.g. a Markdown prefix such as "# ".
    func droppingPrefix(utf16Count count: Int) -> RichText {
        split(atUTF16Offset: count).1
    }

    /// Plain text without inline styles, e.g. for code blocks.
    var withoutStyles: RichText { RichText(plainText) }
}
