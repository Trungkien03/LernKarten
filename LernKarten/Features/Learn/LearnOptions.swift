import Foundation

struct LearnOptions: Equatable {
    static let roundSizeRange = 5...20

    var direction: StudyDirection = AppSettings.defaultStudyDirection
    var isMultipleChoiceEnabled = true
    var isWrittenEnabled = true
    var roundSize = AppSettings.learnRoundSize
    var isStarredOnly = false

    var hasAnyQuestionType: Bool { isMultipleChoiceEnabled || isWrittenEnabled }
}
