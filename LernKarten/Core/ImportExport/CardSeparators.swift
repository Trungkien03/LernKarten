import Foundation

/// Separator between a term and its definition — mirrors Quizlet's import options.
enum TermSeparatorOption: String, CaseIterable, Identifiable {
    case tab
    case comma
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tab: "Tab"
        case .comma: String(localized: "import.separator.comma", bundle: .appLanguage)
        case .custom: String(localized: "import.separator.custom", bundle: .appLanguage)
        }
    }
}

/// Separator between two cards — mirrors Quizlet's import options.
enum CardSeparatorOption: String, CaseIterable, Identifiable {
    case newLine
    case semicolon
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newLine: String(localized: "import.separator.newLine", bundle: .appLanguage)
        case .semicolon: String(localized: "import.separator.semicolon", bundle: .appLanguage)
        case .custom: String(localized: "import.separator.custom", bundle: .appLanguage)
        }
    }
}

/// The full separator configuration used for both import and export.
struct CardSeparators: Equatable {
    var termOption: TermSeparatorOption = .tab
    var customTermSeparator = " - "
    var cardOption: CardSeparatorOption = .newLine
    var customCardSeparator = "\n\n"

    static let quizletDefault = CardSeparators()

    var termSeparator: String {
        switch termOption {
        case .tab: "\t"
        case .comma: ","
        case .custom: Self.unescaped(customTermSeparator)
        }
    }

    var cardSeparator: String {
        switch cardOption {
        case .newLine: "\n"
        case .semicolon: ";"
        case .custom: Self.unescaped(customCardSeparator)
        }
    }

    /// Lets users type `\n` or `\t` in a custom separator field.
    private static func unescaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\t", with: "\t")
    }
}
