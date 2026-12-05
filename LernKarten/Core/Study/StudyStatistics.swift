import Foundation

/// Figures behind the Statistics screen, computed from the cards' own counters
/// and the daily activity logs. Pure value type, so it is easy to test.
struct StudyStatistics {
    struct DailyActivity: Identifiable, Equatable {
        let day: Date
        var correctAnswers = 0
        var incorrectAnswers = 0
        var viewedCards = 0
        var studySeconds: Double = 0

        var id: Date { day }
        var answers: Int { correctAnswers + incorrectAnswers }
        var isActive: Bool { answers > 0 || viewedCards > 0 || studySeconds >= StudyStatistics.activeDayMinimumSeconds }
    }

    struct ModeActivity: Identifiable, Equatable {
        let mode: StudyMode
        let count: Int
        var id: StudyMode { mode }
    }

    /// Studying at least this long counts a day toward the streak even without answers.
    static let activeDayMinimumSeconds: Double = 60
    static let hardestCardLimit = 8
    static let hardestCardMinimumAnswers = 2

    let totalCardCount: Int
    let stageCounts: [LearnStage: Int]
    let correctAnswers: Int
    let incorrectAnswers: Int
    let studiedCardCount: Int
    let flashcardViews: Int
    /// One entry per day of the chosen range, oldest first, including empty days.
    let dailyActivity: [DailyActivity]
    let currentDayStreak: Int
    let longestDayStreak: Int
    let todayActivity: DailyActivity
    let rangeStudySeconds: Double
    let modeActivity: [ModeActivity]
    let hardestCards: [Flashcard]

    init(cards: [Flashcard], logs: [StudyActivityLog], dayCount: Int, now: Date = .now, calendar: Calendar = .current) {
        totalCardCount = cards.count
        stageCounts = Dictionary(grouping: cards, by: \.learnStage).mapValues(\.count)
        correctAnswers = cards.map(\.correctAnswerCount).reduce(0, +)
        incorrectAnswers = cards.map(\.incorrectAnswerCount).reduce(0, +)
        studiedCardCount = cards.filter { $0.learnStage != .notStudied || $0.totalAnswerCount > 0 }.count
        flashcardViews = cards.map(\.flashcardViewCount).reduce(0, +)

        let activityByDay = Self.activityByDay(from: logs, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        dailyActivity = (0..<max(dayCount, 1)).reversed().compactMap { daysAgo in
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { return nil }
            return activityByDay[day] ?? DailyActivity(day: day)
        }
        todayActivity = activityByDay[today] ?? DailyActivity(day: today)
        rangeStudySeconds = dailyActivity.map(\.studySeconds).reduce(0, +)

        let activeDays = Set(activityByDay.values.filter(\.isActive).map(\.day))
        currentDayStreak = Self.currentStreak(activeDays: activeDays, today: today, calendar: calendar)
        longestDayStreak = Self.longestStreak(activeDays: activeDays, calendar: calendar)

        modeActivity = StudyMode.allCases.map { mode in
            let count = mode == .flashcards
                ? cards.map { $0.flashcardViewCount + $0.flashcardAnswerCount }.reduce(0, +)
                : cards.map { $0.answerCount(for: mode) }.reduce(0, +)
            return ModeActivity(mode: mode, count: count)
        }

        hardestCards = cards
            .filter { $0.totalAnswerCount >= Self.hardestCardMinimumAnswers && $0.incorrectAnswerCount > 0 }
            .sorted { lhs, rhs in
                let lhsAccuracy = lhs.accuracy ?? 1
                let rhsAccuracy = rhs.accuracy ?? 1
                if lhsAccuracy != rhsAccuracy { return lhsAccuracy < rhsAccuracy }
                return lhs.incorrectAnswerCount > rhs.incorrectAnswerCount
            }
            .prefix(Self.hardestCardLimit)
            .map { $0 }
    }

    var totalAnswers: Int { correctAnswers + incorrectAnswers }

    var accuracy: Double? {
        totalAnswers > 0 ? Double(correctAnswers) / Double(totalAnswers) : nil
    }

    func count(of stage: LearnStage) -> Int { stageCounts[stage] ?? 0 }

    var masteredFraction: Double {
        totalCardCount > 0 ? Double(count(of: .mastered)) / Double(totalCardCount) : 0
    }

    var hasAnyActivity: Bool { studiedCardCount > 0 || dailyActivity.contains(where: \.isActive) }

    // MARK: - Private

    private static func activityByDay(from logs: [StudyActivityLog], calendar: Calendar) -> [Date: DailyActivity] {
        var result: [Date: DailyActivity] = [:]
        for log in logs {
            let day = calendar.startOfDay(for: log.day)
            var activity = result[day] ?? DailyActivity(day: day)
            activity.correctAnswers += log.correctAnswerCount
            activity.incorrectAnswers += log.incorrectAnswerCount
            activity.viewedCards += log.viewedCardCount
            activity.studySeconds += log.studySeconds
            result[day] = activity
        }
        return result
    }

    /// Consecutive active days ending today — or yesterday, so the streak survives until the day is over.
    private static func currentStreak(activeDays: Set<Date>, today: Date, calendar: Calendar) -> Int {
        var day = activeDays.contains(today) ? today : (calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        var streak = 0
        while activeDays.contains(day) {
            streak += 1
            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previousDay
        }
        return streak
    }

    private static func longestStreak(activeDays: Set<Date>, calendar: Calendar) -> Int {
        var longest = 0
        for day in activeDays {
            // Only start counting at the first day of a run.
            if let previousDay = calendar.date(byAdding: .day, value: -1, to: day), activeDays.contains(previousDay) { continue }
            var length = 1
            var nextDay = day
            while let following = calendar.date(byAdding: .day, value: 1, to: nextDay), activeDays.contains(following) {
                length += 1
                nextDay = following
            }
            longest = max(longest, length)
        }
        return longest
    }
}
