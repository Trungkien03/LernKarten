#if DEBUG
import Foundation
import SwiftData

/// Debug-only: realistic progress for App Store screenshots.
/// Launch with `-ScreenshotDemo YES`; never compiled into release builds.
enum ScreenshotDemoData {
    private static let launchArgument = "ScreenshotDemo"
    private static let screenLaunchArgument = "ScreenshotScreen"

    /// The screen to open at launch: `-ScreenshotScreen statistics`.
    enum Screen: String {
        case library, detail, flashcards, flashcardBack, learn, write, match, test, testResult
        case statistics, statisticsBottom, cardStatistics, settings, storage, importText

        var needsStudySet: Bool {
            switch self {
            case .library, .statistics, .statisticsBottom, .settings, .storage, .importText: false
            default: true
            }
        }

        var studyMode: StudyMode? {
            switch self {
            case .flashcards, .flashcardBack: .flashcards
            case .learn: .learn
            case .write: .write
            case .match: .match
            case .test, .testResult: .test
            default: nil
            }
        }
    }

    static var screen: Screen? {
        guard isEnabled else { return nil }
        return UserDefaults.standard.string(forKey: screenLaunchArgument).flatMap(Screen.init(rawValue:))
    }

    static func isShowing(_ candidate: Screen) -> Bool { screen == candidate }

    /// The 1,192-card German set, which has example sentences on its cards.
    @MainActor
    static func featuredStudySet(in context: ModelContext) -> StudySet? {
        let studySets = (try? context.fetch(FetchDescriptor<StudySet>())) ?? []
        return studySets.first { $0.sourceIdentifier == SampleDataSeeder.sampleSourceIdentifier } ?? studySets.first
    }

    static let importSampleText = """
    die Wohnung\tcăn hộ
    der Bahnhof\tnhà ga
    das Frühstück\tbữa sáng
    die Haltestelle\ttrạm dừng xe buýt
    der Termin\tcuộc hẹn
    einkaufen\tđi mua sắm
    pünktlich\tđúng giờ
    """

    /// Empty defaults for the seeders, so screenshot mode always seeds its in-memory store
    /// and never marks the real app as seeded.
    static let scratchDefaults: UserDefaults = {
        let suiteName = "LernKarten.ScreenshotDemo"
        UserDefaults().removePersistentDomain(forName: suiteName)
        return UserDefaults(suiteName: suiteName) ?? .standard
    }()

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: launchArgument)
    }

    @MainActor
    static func applyIfRequested(in context: ModelContext) {
        guard isEnabled else { return }
        let studySets = (try? context.fetch(FetchDescriptor<StudySet>())) ?? []
        for studySet in studySets {
            for (index, card) in studySet.orderedCards.enumerated() {
                switch index % 7 {
                case 0, 3, 5: card.learnStage = .mastered
                case 1, 4: card.learnStage = .learning
                default: card.learnStage = .notStudied
                }
                card.isStarred = index % 6 == 2
                guard card.learnStage != .notStudied else { continue }
                card.correctAnswerCount = 2 + index % 5
                card.incorrectAnswerCount = index % 3 == 1 ? 3 : index % 2
                card.correctStreak = card.learnStage == .mastered ? 2 + index % 3 : index % 2
                card.flashcardViewCount = 3 + index % 4
                card.learnAnswerCount = 2 + index % 3
                card.writeAnswerCount = index % 3
                card.testAnswerCount = index % 2 + 1
                card.matchAnswerCount = index % 4
                card.firstStudiedAt = .now.addingTimeInterval(-Double(20 + index % 9) * 86_400)
                card.lastStudiedAt = .now.addingTimeInterval(-Double(index % 5) * 86_400)
            }
            studySet.bestMatchDuration = 17.8
            if studySet.sourceIdentifier == SampleDataSeeder.sampleSourceIdentifier {
                studySet.flashcardLastPosition = 36
                studySet.flashcardLastStudiedAt = .now.addingTimeInterval(-3_600)
                studySet.orderedCards.prefix(37).forEach { $0.flashcardViewedAt = .now }
            }
        }
        insertActivityHistory(in: context)
        try? context.save()
    }

    /// 30 days of believable activity with a 12-day streak ending today.
    @MainActor
    private static func insertActivityHistory(in context: ModelContext) {
        try? context.delete(model: StudyActivityLog.self)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let restDays: Set<Int> = [12, 16, 17, 23, 27]
        for daysAgo in 0..<30 where !restDays.contains(daysAgo) {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let intensity = [18, 26, 34, 22, 41, 30, 15][daysAgo % 7]
            let learnLog = StudyActivityLog(day: day, mode: .learn)
            learnLog.answerCount = intensity
            learnLog.correctAnswerCount = intensity * 4 / 5
            learnLog.studySeconds = Double(intensity) * 32
            let flashcardLog = StudyActivityLog(day: day, mode: .flashcards)
            flashcardLog.viewedCardCount = intensity + 10
            flashcardLog.studySeconds = Double(intensity) * 20
            let testLog = StudyActivityLog(day: day, mode: .test)
            testLog.answerCount = daysAgo % 3 == 0 ? 20 : 0
            testLog.correctAnswerCount = daysAgo % 3 == 0 ? 17 : 0
            testLog.studySeconds = daysAgo % 3 == 0 ? 420 : 0
            [learnLog, flashcardLog, testLog].forEach(context.insert)
        }
    }
}
#endif
