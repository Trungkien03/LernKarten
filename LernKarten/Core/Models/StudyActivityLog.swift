import Foundation
import SwiftData

/// How much was studied on one day in one study mode — feeds the activity charts and the day streak.
///
/// Each device keeps its own row per day and mode; iCloud syncs them and readers sum the rows,
/// so no unique constraint (unsupported by CloudKit) is needed.
@Model
final class StudyActivityLog {
    /// Start of the local day.
    var day: Date = Date.distantPast
    var modeRawValue: String = ""
    var answerCount: Int = 0
    var correctAnswerCount: Int = 0
    var viewedCardCount: Int = 0
    var studySeconds: Double = 0

    init(day: Date, mode: StudyMode) {
        self.day = day
        self.modeRawValue = mode.rawValue
    }

    var mode: StudyMode? { StudyMode(rawValue: modeRawValue) }
    var incorrectAnswerCount: Int { max(answerCount - correctAnswerCount, 0) }
}

extension StudyActivityLog {
    /// Adds activity to today's row for `mode`, creating the row when needed.
    @MainActor
    static func record(
        in context: ModelContext,
        mode: StudyMode,
        answers: Int = 0,
        correctAnswers: Int = 0,
        viewedCards: Int = 0,
        seconds: TimeInterval = 0,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let day = calendar.startOfDay(for: now)
        let modeRawValue = mode.rawValue
        var descriptor = FetchDescriptor<StudyActivityLog>(
            predicate: #Predicate { $0.day == day && $0.modeRawValue == modeRawValue }
        )
        descriptor.fetchLimit = 1
        let log = (try? context.fetch(descriptor))?.first ?? {
            let newLog = StudyActivityLog(day: day, mode: mode)
            context.insert(newLog)
            return newLog
        }()
        log.answerCount += answers
        log.correctAnswerCount += correctAnswers
        log.viewedCardCount += viewedCards
        log.studySeconds += seconds
    }
}
