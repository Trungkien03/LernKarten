import Foundation

/// Filters for the card list in Browse.
enum CardFilter: String, CaseIterable, Identifiable {
    case all
    case starred
    case notStudied
    case learning
    case mastered

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: String(localized: "cardFilter.all", bundle: .appLanguage)
        case .starred: String(localized: "cardFilter.starred", bundle: .appLanguage)
        case .notStudied: LearnStage.notStudied.title
        case .learning: LearnStage.learning.title
        case .mastered: LearnStage.mastered.title
        }
    }

    func includes(_ card: Flashcard) -> Bool {
        switch self {
        case .all: true
        case .starred: card.isStarred
        case .notStudied: card.learnStage == .notStudied
        case .learning: card.learnStage == .learning
        case .mastered: card.learnStage == .mastered
        }
    }
}
