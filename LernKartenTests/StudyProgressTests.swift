import Foundation
import SwiftData
import Testing
@testable import LernKarten

@MainActor
struct StudyProgressTests {
    /// Kept alive for the whole test: a context outlives its container otherwise.
    private let container = ModelContainerFactory.makeContainer(inMemory: true)
    private var context: ModelContext { container.mainContext }

    private func makeCard(in context: ModelContext) -> Flashcard {
        let studySet = StudySet(title: "Lektion 1")
        context.insert(studySet)
        let card = Flashcard(term: "der Hund", definition: "con chó", position: 0)
        card.studySet = studySet
        context.insert(card)
        return card
    }

    @Test func everyModeMovesACardOutOfNotStudied() {
        for mode in StudyMode.allCases {
            let card = makeCard(in: context)
            card.recordAnswer(isCorrect: false, in: mode)
            #expect(card.learnStage == .learning, "mode \(mode)")
            #expect(card.answerCount(for: mode) == 1)
            #expect(card.firstStudiedAt != nil)
        }
    }

    @Test func consecutiveCorrectAnswersMasterACardAndAMistakeDemotesIt() {
        let card = makeCard(in: context)

        card.recordAnswer(isCorrect: true, in: .test)
        #expect(card.learnStage == .learning)
        card.recordAnswer(isCorrect: true, in: .write)
        #expect(card.learnStage == .mastered)
        #expect(card.correctStreak == 2)

        card.recordAnswer(isCorrect: false, in: .flashcards)
        #expect(card.learnStage == .learning)
        #expect(card.correctStreak == 0)
        #expect(card.accuracy == 2.0 / 3.0)
    }

    @Test func matchNeverMastersACard() {
        let card = makeCard(in: context)
        for _ in 0..<5 { card.recordAnswer(isCorrect: true, in: .match) }
        #expect(card.learnStage == .learning)
        #expect(card.matchAnswerCount == 5)
    }

    @Test func flippingAFlashcardCountsAsStudying() {
        let card = makeCard(in: context)
        card.recordFlashcardView()
        #expect(card.learnStage == .notStudied)
        card.recordFlashcardFlip()
        #expect(card.learnStage == .learning)
        #expect(card.flashcardViewCount == 1)
    }

    @Test func answersAreLoggedPerDayAndMode() throws {
        let card = makeCard(in: context)
        card.recordAnswer(isCorrect: true, in: .learn, updatesStage: false)
        card.recordAnswer(isCorrect: false, in: .learn, updatesStage: false)
        card.recordAnswer(isCorrect: true, in: .test)

        let logs = try context.fetch(FetchDescriptor<StudyActivityLog>())
        #expect(logs.count == 2)
        let learnLog = try #require(logs.first { $0.mode == .learn })
        #expect(learnLog.answerCount == 2)
        #expect(learnLog.correctAnswerCount == 1)
        #expect(card.learnStage == .learning)
    }

    @Test func statisticsComputeStreaksAndDailyActivity() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let today = calendar.startOfDay(for: now)
        // Active today, yesterday and 2 days ago; a gap; then 4 days in a row earlier.
        for daysAgo in [0, 1, 2, 5, 6, 7, 8] {
            let log = StudyActivityLog(day: calendar.date(byAdding: .day, value: -daysAgo, to: today)!, mode: .learn)
            log.answerCount = 3
            log.correctAnswerCount = 2
            context.insert(log)
        }
        let logs = (try? context.fetch(FetchDescriptor<StudyActivityLog>())) ?? []

        let statistics = StudyStatistics(cards: [], logs: logs, dayCount: 7, now: now, calendar: calendar)

        #expect(statistics.currentDayStreak == 3)
        #expect(statistics.longestDayStreak == 4)
        #expect(statistics.dailyActivity.count == 7)
        #expect(statistics.dailyActivity.last?.answers == 3)
        #expect(statistics.todayActivity.correctAnswers == 2)
    }

    @Test func migrationMarksPreviouslyStudiedCardsAsLearning() {
        let viewedCard = makeCard(in: context)
        viewedCard.flashcardViewedAt = .now
        let answeredCard = makeCard(in: context)
        answeredCard.correctAnswerCount = 1
        let untouchedCard = makeCard(in: context)

        ProgressMigration.migrate(in: context)

        #expect(viewedCard.learnStage == .learning)
        #expect(answeredCard.learnStage == .learning)
        #expect(untouchedCard.learnStage == .notStudied)
    }

    @Test func historyCleanupKeepsRecentDays() {
        let now = Date.now
        for daysAgo in [0, 10, 100, 200] {
            context.insert(StudyActivityLog(day: Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!, mode: .write))
        }
        let removed = LibraryOrganizer.deleteActivityHistory(olderThanDays: 90, in: context, now: now)
        #expect(removed == 2)
        let remaining = (try? context.fetchCount(FetchDescriptor<StudyActivityLog>())) ?? 0
        #expect(remaining == 2)
    }
}

@MainActor
struct StorageCleanupTests {
    private let container = ModelContainerFactory.makeContainer(inMemory: true)
    private var context: ModelContext { container.mainContext }

    @Test func deletingAFolderWithContentsRemovesNestedSets() throws {
        let parent = LibraryOrganizer.createFolder(named: "Deutsch", in: nil, context: context)
        let child = LibraryOrganizer.createFolder(named: "A1", in: parent, context: context)
        let keptSet = StudySet(title: "Ngoài thư mục")
        let nestedSet = StudySet(title: "Lektion 1")
        [keptSet, nestedSet].forEach(context.insert)
        LibraryOrganizer.move(nestedSet, to: child)
        try context.save()

        LibraryOrganizer.deleteFolderAndContents(parent, context: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<StudyFolder>()) == 0)
        let remainingTitles = try context.fetch(FetchDescriptor<StudySet>()).map(\.title)
        #expect(remainingTitles == ["Ngoài thư mục"])
    }

    @Test func emptyItemsCleanupKeepsSetsWithCards() throws {
        let emptyFolder = LibraryOrganizer.createFolder(named: "Trống", in: nil, context: context)
        _ = emptyFolder
        let emptySet = StudySet(title: "Trống")
        let fullSet = StudySet(title: "Có thẻ")
        [emptySet, fullSet].forEach(context.insert)
        let card = Flashcard(term: "das Haus", definition: "ngôi nhà", position: 0)
        card.studySet = fullSet
        context.insert(card)
        try context.save()

        let removed = LibraryOrganizer.deleteEmptyItems(in: context)

        #expect(removed == 2)
        #expect(try context.fetch(FetchDescriptor<StudySet>()).map(\.title) == ["Có thẻ"])
    }

    @Test func memoryFootprintIsReported() {
        #expect((StorageInspector.memoryFootprint() ?? 0) > 0)
    }
}
