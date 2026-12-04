import Foundation

/// Which side of a card is shown as the prompt and which side must be answered.
enum StudyDirection: String, CaseIterable, Identifiable {
    /// Show the term (German), answer with the definition (Vietnamese).
    case termToDefinition
    /// Show the definition (Vietnamese), answer with the term (German).
    case definitionToTerm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .termToDefinition: String(localized: "Trả lời bằng định nghĩa")
        case .definitionToTerm: String(localized: "Trả lời bằng thuật ngữ")
        }
    }

    /// Short label for compact pickers ("Trả lời bằng: Thuật ngữ").
    var answerSideTitle: String {
        switch self {
        case .termToDefinition: String(localized: "Định nghĩa")
        case .definitionToTerm: String(localized: "Thuật ngữ")
        }
    }

    var promptLabel: String {
        switch self {
        case .termToDefinition: String(localized: "Thuật ngữ")
        case .definitionToTerm: String(localized: "Định nghĩa")
        }
    }

    var isPromptTerm: Bool { self == .termToDefinition }

    func prompt(for card: Flashcard) -> String {
        isPromptTerm ? card.term : card.meaning
    }

    func answer(for card: Flashcard) -> String {
        isPromptTerm ? card.meaning : card.term
    }
}
