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
        case .flashcards: String(localized: "Thẻ ghi nhớ", bundle: .appLanguage)
        case .learn: String(localized: "Học", bundle: .appLanguage)
        case .write: String(localized: "Viết chính tả", bundle: .appLanguage)
        case .match: String(localized: "Ghép thẻ", bundle: .appLanguage)
        case .test: String(localized: "Kiểm tra", bundle: .appLanguage)
        }
    }

    var subtitle: String {
        switch self {
        case .flashcards: String(localized: "Lật thẻ, ôn nhanh", bundle: .appLanguage)
        case .learn: String(localized: "Trắc nghiệm → tự gõ, theo tiến độ", bundle: .appLanguage)
        case .write: String(localized: "Gõ lại đáp án đúng chính tả", bundle: .appLanguage)
        case .match: String(localized: "Ghép cặp nhanh nhất có thể", bundle: .appLanguage)
        case .test: String(localized: "Đề kiểm tra tổng hợp", bundle: .appLanguage)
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
