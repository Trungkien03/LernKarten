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
        case .termToDefinition: "Trả lời bằng định nghĩa"
        case .definitionToTerm: "Trả lời bằng thuật ngữ"
        }
    }

    /// Short label for compact pickers ("Trả lời bằng: Thuật ngữ").
    var answerSideTitle: String {
        switch self {
        case .termToDefinition: "Định nghĩa"
        case .definitionToTerm: "Thuật ngữ"
        }
    }

    var promptLabel: String {
        switch self {
        case .termToDefinition: "Thuật ngữ"
        case .definitionToTerm: "Định nghĩa"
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
