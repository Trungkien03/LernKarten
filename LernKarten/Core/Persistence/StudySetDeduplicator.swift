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
        let removedFolderCount = mergeDuplicateFolders(in: context)

        let identifiedSets = (try? context.fetch(FetchDescriptor<StudySet>(
            predicate: #Predicate { $0.sourceIdentifier != nil }
        ))) ?? []
        let setsBySource = Dictionary(grouping: identifiedSets) { $0.sourceIdentifier ?? "" }

        var removedSetCount = 0
        for duplicateSets in setsBySource.values where duplicateSets.count > 1 {
            // iCloud delivers a set before all of its cards. Merging a half-downloaded copy would drop
            // the progress of cards still on the way, so wait until every copy is complete.
            let completeSets = duplicateSets.filter(isFullyDownloaded)
            guard completeSets.count > 1 else { continue }
            // Every device must pick the same survivor, otherwise each would delete the other's copy.
            let sortedSets = completeSets.sorted(by: isPreferredSurvivor)
            guard let survivingSet = sortedSets.first else { continue }
            for duplicateSet in sortedSets.dropFirst() {
                merge(duplicateSet, into: survivingSet)
                context.delete(duplicateSet)
                removedSetCount += 1
            }
        }
        if removedSetCount + removedFolderCount > 0 {
            try? context.save()
        }
        return removedSetCount + removedFolderCount
    }

    /// Bundled folders created on several devices become one; their content moves into the oldest.
    private static func mergeDuplicateFolders(in context: ModelContext) -> Int {
        let identifiedFolders = (try? context.fetch(FetchDescriptor<StudyFolder>(
            predicate: #Predicate { $0.sourceIdentifier != nil }
        ))) ?? []
        var removedFolderCount = 0
        for duplicateFolders in Dictionary(grouping: identifiedFolders, by: { $0.sourceIdentifier ?? "" }).values
        where duplicateFolders.count > 1 {
            let sortedFolders = duplicateFolders.sorted {
                $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.name < $1.name
            }
            guard let survivingFolder = sortedFolders.first else { continue }
            for duplicateFolder in sortedFolders.dropFirst() {
                duplicateFolder.studySetList.forEach { $0.folder = survivingFolder }
                duplicateFolder.subfolderList.forEach { $0.parent = survivingFolder }
                context.delete(duplicateFolder)
                removedFolderCount += 1
            }
        }
        return removedFolderCount
    }

    private static func isFullyDownloaded(_ studySet: StudySet) -> Bool {
        guard
            let sourceIdentifier = studySet.sourceIdentifier,
            let expectedCardCount = BundledContent.expectedCardCount(forSource: sourceIdentifier)
        else { return true }
        return studySet.cardList.count >= expectedCardCount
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
        survivingSet.folder = survivingSet.folder ?? duplicateSet.folder
        // Resume Flashcards wherever the user studied most recently.
        if (duplicateSet.flashcardLastStudiedAt ?? .distantPast) > (survivingSet.flashcardLastStudiedAt ?? .distantPast) {
            survivingSet.flashcardLastPosition = duplicateSet.flashcardLastPosition
            survivingSet.flashcardShuffleSeed = duplicateSet.flashcardShuffleSeed
            survivingSet.flashcardLastStudiedAt = duplicateSet.flashcardLastStudiedAt
        }
    }

    /// Keeps the furthest progress: highest stage, most answers, starred if starred anywhere.
    static func mergeProgress(from sourceCard: Flashcard, into targetCard: Flashcard) {
        targetCard.learnStage = max(targetCard.learnStage, sourceCard.learnStage)
        targetCard.correctAnswerCount = max(targetCard.correctAnswerCount, sourceCard.correctAnswerCount)
        targetCard.incorrectAnswerCount = max(targetCard.incorrectAnswerCount, sourceCard.incorrectAnswerCount)
        targetCard.isStarred = targetCard.isStarred || sourceCard.isStarred
        targetCard.correctStreak = max(targetCard.correctStreak, sourceCard.correctStreak)
        targetCard.flashcardViewCount = max(targetCard.flashcardViewCount, sourceCard.flashcardViewCount)
        targetCard.flashcardAnswerCount = max(targetCard.flashcardAnswerCount, sourceCard.flashcardAnswerCount)
        targetCard.learnAnswerCount = max(targetCard.learnAnswerCount, sourceCard.learnAnswerCount)
        targetCard.writeAnswerCount = max(targetCard.writeAnswerCount, sourceCard.writeAnswerCount)
        targetCard.matchAnswerCount = max(targetCard.matchAnswerCount, sourceCard.matchAnswerCount)
        targetCard.testAnswerCount = max(targetCard.testAnswerCount, sourceCard.testAnswerCount)
        if let sourceFirstDate = sourceCard.firstStudiedAt {
            targetCard.firstStudiedAt = min(targetCard.firstStudiedAt ?? sourceFirstDate, sourceFirstDate)
        }
        if let sourceDate = sourceCard.lastStudiedAt {
            targetCard.lastStudiedAt = max(targetCard.lastStudiedAt ?? sourceDate, sourceDate)
        }
        if let sourceViewedDate = sourceCard.flashcardViewedAt {
            targetCard.flashcardViewedAt = max(targetCard.flashcardViewedAt ?? sourceViewedDate, sourceViewedDate)
        }
    }

    private static func normalizedTerm(_ term: String) -> String {
        term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
