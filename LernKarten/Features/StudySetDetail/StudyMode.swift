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
        case .flashcards: "Thẻ ghi nhớ"
        case .learn: "Học"
        case .write: "Viết chính tả"
        case .match: "Ghép thẻ"
        case .test: "Kiểm tra"
        }
    }

    var subtitle: String {
        switch self {
        case .flashcards: "Lật thẻ, ôn nhanh"
        case .learn: "Trắc nghiệm → tự gõ, theo tiến độ"
        case .write: "Gõ lại đáp án đúng chính tả"
        case .match: "Ghép cặp nhanh nhất có thể"
        case .test: "Đề kiểm tra tổng hợp"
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
