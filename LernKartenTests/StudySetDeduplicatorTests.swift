import Foundation
import SwiftData
import Testing
@testable import LernKarten

@MainActor
struct StudySetDeduplicatorTests {
    @Test func mergesDuplicateSampleSetsAndKeepsFurthestProgress() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let olderSet = makeSet(title: "Sample", createdAt: .distantPast, in: context)
        let newerSet = makeSet(title: "Sample", createdAt: .now, in: context)

        let olderCard = try #require(olderSet.cardList.first { $0.term == "der Mann" })
        olderCard.learnStage = .learning
        let newerCard = try #require(newerSet.cardList.first { $0.term == "der Mann" })
        newerCard.learnStage = .mastered
        newerCard.isStarred = true
        let onlyInNewer = Flashcard(term: "die Frau", definition: "người phụ nữ", position: 9)
        onlyInNewer.studySet = newerSet
        newerSet.bestMatchDuration = 12

        let removedCount = StudySetDeduplicator.mergeDuplicates(in: context)

        #expect(removedCount == 1)
        let remainingSets = try context.fetch(FetchDescriptor<StudySet>())
        #expect(remainingSets.count == 1)
        let survivor = try #require(remainingSets.first)
        #expect(survivor.createdAt == .distantPast)
        let mergedCard = try #require(survivor.cardList.first { $0.term == "der Mann" })
        #expect(mergedCard.learnStage == .mastered)
        #expect(mergedCard.isStarred)
        #expect(survivor.cardList.contains { $0.term == "die Frau" })
        #expect(survivor.bestMatchDuration == 12)
    }

    @Test func leavesUserCreatedSetsAlone() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let firstSet = StudySet(title: "Của tôi")
        let secondSet = StudySet(title: "Của tôi")
        context.insert(firstSet)
        context.insert(secondSet)

        #expect(StudySetDeduplicator.mergeDuplicates(in: context) == 0)
        #expect(try context.fetch(FetchDescriptor<StudySet>()).count == 2)
    }

    private func makeSet(title: String, createdAt: Date, in context: ModelContext) -> StudySet {
        // A non-sample source: completeness only matters for the bundled sample set.
        let studySet = StudySet(title: title, createdAt: createdAt, sourceIdentifier: "test.bundled-set")
        context.insert(studySet)
        let card = Flashcard(term: "der Mann", definition: "người đàn ông", position: 0)
        card.studySet = studySet
        return studySet
    }
}

@MainActor
struct StudySetDeduplicatorDownloadTests {
    @Test func waitsUntilEverySampleCopyHasAllItsCards() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let completeSet = try #require(SampleDataSeeder.insertSampleSet(into: context))
        completeSet.createdAt = .distantPast

        // A copy from another device whose cards are still downloading.
        let partialSet = StudySet(title: completeSet.title, sourceIdentifier: SampleDataSeeder.sampleSourceIdentifier)
        context.insert(partialSet)
        let downloadedCard = Flashcard(term: "der Mann, die Männer", definition: "Người đàn ông", position: 0)
        downloadedCard.studySet = partialSet

        #expect(StudySetDeduplicator.mergeDuplicates(in: context) == 0)
        #expect(try context.fetch(FetchDescriptor<StudySet>()).count == 2)
    }
}
