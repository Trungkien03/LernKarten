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
        case .flashcards: String(localized: "Thẻ ghi nhớ")
        case .learn: String(localized: "Học")
        case .write: String(localized: "Viết chính tả")
        case .match: String(localized: "Ghép thẻ")
        case .test: String(localized: "Kiểm tra")
        }
    }

    var subtitle: String {
        switch self {
        case .flashcards: String(localized: "Lật thẻ, ôn nhanh")
        case .learn: String(localized: "Trắc nghiệm → tự gõ, theo tiến độ")
        case .write: String(localized: "Gõ lại đáp án đúng chính tả")
        case .match: String(localized: "Ghép cặp nhanh nhất có thể")
        case .test: String(localized: "Đề kiểm tra tổng hợp")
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
