import SwiftUI

/// How well a card is known in Learn mode.
/// A card moves `notStudied → learning` after a correct multiple-choice answer
/// and `learning → mastered` after a correct written answer.
enum LearnStage: Int, CaseIterable, Comparable {
    case notStudied = 0
    case learning = 1
    case mastered = 2

    static func < (lhs: LearnStage, rhs: LearnStage) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var title: String {
        switch self {
        case .notStudied: String(localized: "learnStage.notStudied", bundle: .appLanguage)
        case .learning: String(localized: "learnStage.learning", bundle: .appLanguage)
        case .mastered: String(localized: "learnStage.mastered", bundle: .appLanguage)
        }
    }

    var tintColor: Color {
        switch self {
        case .notStudied: .secondary
        case .learning: .orange
        case .mastered: .green
        }
    }
}
