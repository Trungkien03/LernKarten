import Foundation
import SwiftData

/// Merges copies of the same bundled study set that were created on different devices
/// before iCloud sync connected them — keeping the learning progress from every copy.
enum StudySetDeduplicator {
    /// Merges duplicates and returns the number of study sets removed.
    @MainActor
    @discardableResult
    static func mergeDuplicates(in context: ModelContext) -> Int {
        SampleDataSeeder.tagLegacySampleSets(in: context)

        let identifiedSets = (try? context.fetch(FetchDescriptor<StudySet>(
            predicate: #Predicate { $0.sourceIdentifier != nil }
        ))) ?? []
        let setsBySource = Dictionary(grouping: identifiedSets) { $0.sourceIdentifier ?? "" }

        var removedSetCount = 0
        for duplicateSets in setsBySource.values where duplicateSets.count > 1 {
            // Every device must pick the same survivor, otherwise each would delete the other's copy.
            let sortedSets = duplicateSets.sorted(by: isPreferredSurvivor)
            guard let survivingSet = sortedSets.first else { continue }
            for duplicateSet in sortedSets.dropFirst() {
                merge(duplicateSet, into: survivingSet)
                context.delete(duplicateSet)
                removedSetCount += 1
            }
        }
        if removedSetCount > 0 {
            try? context.save()
        }
        return removedSetCount
    }

    /// Oldest set wins; ties are broken by values that are identical on every device.
    private static func isPreferredSurvivor(_ first: StudySet, _ second: StudySet) -> Bool {
        if first.createdAt != second.createdAt { return first.createdAt < second.createdAt }
        if first.cardList.count != second.cardList.count { return first.cardList.count > second.cardList.count }
        return first.title < second.title
    }

    private static func merge(_ duplicateSet: StudySet, into survivingSet: StudySet) {
        var survivingCardsByTerm: [String: Flashcard] = [:]
        for card in survivingSet.cardList {
            survivingCardsByTerm[normalizedTerm(card.term)] = card
        }

        for duplicateCard in duplicateSet.cardList {
            if let survivingCard = survivingCardsByTerm[normalizedTerm(duplicateCard.term)] {
                mergeProgress(from: duplicateCard, into: survivingCard)
            } else {
                // A card that only exists in the duplicate moves over instead of being deleted.
                duplicateCard.position = survivingSet.nextCardPosition
                duplicateCard.studySet = survivingSet
            }
        }

        if let duplicateBest = duplicateSet.bestMatchDuration {
            survivingSet.bestMatchDuration = min(survivingSet.bestMatchDuration ?? duplicateBest, duplicateBest)
        }
        survivingSet.updatedAt = max(survivingSet.updatedAt, duplicateSet.updatedAt)
    }

    /// Keeps the furthest progress: highest stage, most answers, starred if starred anywhere.
    static func mergeProgress(from sourceCard: Flashcard, into targetCard: Flashcard) {
        targetCard.learnStage = max(targetCard.learnStage, sourceCard.learnStage)
        targetCard.correctAnswerCount = max(targetCard.correctAnswerCount, sourceCard.correctAnswerCount)
        targetCard.incorrectAnswerCount = max(targetCard.incorrectAnswerCount, sourceCard.incorrectAnswerCount)
        targetCard.isStarred = targetCard.isStarred || sourceCard.isStarred
        if let sourceDate = sourceCard.lastStudiedAt {
            targetCard.lastStudiedAt = max(targetCard.lastStudiedAt ?? sourceDate, sourceDate)
        }
    }

    private static func normalizedTerm(_ term: String) -> String {
        term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
