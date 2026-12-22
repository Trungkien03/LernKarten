import SwiftUI

enum StudyMode: String, CaseIterable, Identifiable, Hashable {
    case flashcards
    case learn
    case write
    case match
    case test

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flashcards: String(localized: "studyMode.flashcards.title", bundle: .appLanguage)
        case .learn: String(localized: "studyMode.learn.title", bundle: .appLanguage)
        case .write: String(localized: "studyMode.write.title", bundle: .appLanguage)
        case .match: String(localized: "studyMode.match.title", bundle: .appLanguage)
        case .test: String(localized: "studyMode.test.title", bundle: .appLanguage)
        }
    }

    var subtitle: String {
        switch self {
        case .flashcards: String(localized: "studyMode.flashcards.description", bundle: .appLanguage)
        case .learn: String(localized: "studyMode.learn.description", bundle: .appLanguage)
        case .write: String(localized: "studyMode.write.description", bundle: .appLanguage)
        case .match: String(localized: "studyMode.match.description", bundle: .appLanguage)
        case .test: String(localized: "studyMode.test.description", bundle: .appLanguage)
        }
    }

    var systemImage: String {
        switch self {
        case .flashcards: "rectangle.on.rectangle.angled"
        case .learn: "brain.head.profile"
        case .write: "keyboard"
        case .match: "square.grid.3x2"
        case .test: "checklist"
        }
    }

    var tintColor: Color {
        switch self {
        case .flashcards: .blue
        case .learn: .purple
        case .write: .teal
        case .match: .orange
        case .test: .pink
        }
    }
}
