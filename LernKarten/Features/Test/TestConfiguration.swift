import Foundation

enum TestQuestionType: String, CaseIterable, Identifiable {
    case trueFalse
    case multipleChoice
    case matching
    case written

    var id: String { rawValue }

    var title: String {
        switch self {
        case .trueFalse: String(localized: "Đúng / Sai", bundle: .appLanguage)
        case .multipleChoice: String(localized: "Trắc nghiệm", bundle: .appLanguage)
        case .matching: String(localized: "Ghép thẻ", bundle: .appLanguage)
        case .written: String(localized: "Tự luận (gõ chính tả)", bundle: .appLanguage)
        }
    }

    var systemImage: String {
        switch self {
        case .trueFalse: "checkmark.circle.badge.xmark"
        case .multipleChoice: "list.bullet.circle"
        case .matching: "arrow.left.arrow.right.circle"
        case .written: "keyboard"
        }
    }
}

struct TestConfiguration: Equatable {
    static let defaultQuestionCount = 20
    static let maximumMatchingGroupSize = 5

    var questionCount = defaultQuestionCount
    var direction: StudyDirection = AppSettings.defaultStudyDirection
    var enabledQuestionTypes: Set<TestQuestionType> = [.multipleChoice, .matching, .written]
    var isStarredOnly = false

    var isValid: Bool { questionCount > 0 && !enabledQuestionTypes.isEmpty }
}
