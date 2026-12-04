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
        let studySet = StudySet(title: title, createdAt: createdAt, sourceIdentifier: SampleDataSeeder.sampleSourceIdentifier)
        context.insert(studySet)
        let card = Flashcard(term: "der Mann", definition: "người đàn ông", position: 0)
        card.studySet = studySet
        return studySet
    }
}
