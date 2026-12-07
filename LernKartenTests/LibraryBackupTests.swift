import Foundation
import SwiftData
import Testing
@testable import LernKarten

@MainActor
struct LibraryBackupTests {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("backup-test-\(UUID().uuidString)", isDirectory: true)
    }

    /// A library with nested folders, progress on every field, history and an unfinished session.
    private func makeLibrary(in context: ModelContext, resumeDirectory: URL) throws -> (set: StudySet, cards: [Flashcard]) {
        let parent = LibraryOrganizer.createFolder(named: "Deutsch", in: nil, context: context)
        let child = LibraryOrganizer.createFolder(named: "A1", in: parent, context: context)
        child.sourceIdentifier = "pack.folder"

        let studySet = StudySet(title: "Lektion 1", summary: "Begrüßung", createdAt: Date(timeIntervalSinceReferenceDate: 1_000.25), sourceIdentifier: "pack.set")
        studySet.folder = child
        studySet.bestMatchDuration = 12.5
        studySet.flashcardLastPosition = 1
        studySet.flashcardShuffleSeed = 42
        studySet.flashcardLastStudiedAt = Date(timeIntervalSinceReferenceDate: 5_000.125)
        context.insert(studySet)
        let looseSet = StudySet(title: "Lose")
        context.insert(looseSet)

        var cards: [Flashcard] = []
        for index in 0..<3 {
            let card = Flashcard(term: "Wort \(index)", definition: "nghĩa \(index)", position: index, isStarred: index == 1)
            card.learnStage = index == 2 ? .mastered : .learning
            card.correctAnswerCount = 3 + index
            card.incorrectAnswerCount = index
            card.lastStudiedAt = Date(timeIntervalSinceReferenceDate: 6_000.5 + Double(index))
            card.firstStudiedAt = Date(timeIntervalSinceReferenceDate: 2_000.75)
            card.flashcardViewedAt = Date(timeIntervalSinceReferenceDate: 7_000.333)
            card.flashcardViewCount = 4
            card.correctStreak = 2
            card.flashcardAnswerCount = 1
            card.learnAnswerCount = 2
            card.writeAnswerCount = 3
            card.matchAnswerCount = 4
            card.testAnswerCount = 5
            context.insert(card)
            card.studySet = studySet
            cards.append(card)
        }
        let log = StudyActivityLog(day: Date(timeIntervalSinceReferenceDate: 86_400), mode: .write)
        log.answerCount = 9
        log.correctAnswerCount = 7
        log.viewedCardCount = 2
        log.studySeconds = 61.5
        context.insert(log)
        try context.save()

        // An unfinished Match pass that refers to the set and two of its cards.
        let setID = StableID.string(for: studySet.persistentModelID)
        let cardIDs = cards.prefix(2).map { StableID.string(for: $0.persistentModelID) }
        try FileManager.default.createDirectory(at: resumeDirectory, withIntermediateDirectories: true)
        try JSONEncoder().encode(["playedCardIDs": cardIDs])
            .write(to: resumeDirectory.appendingPathComponent("match-set-\(setID).json"))
        return (studySet, cards)
    }

    /// The backup without identifiers, which differ after a restore by design.
    private func comparable(_ backup: LibraryBackup) -> LibraryBackup {
        let folderNames = Dictionary(uniqueKeysWithValues: backup.folders.map { ($0.id, $0.name) })
        var copy = backup
        copy.exportedAt = .distantPast
        copy.resumeSnapshots = []
        copy.folders = backup.folders.map { folder in
            var folder = folder
            folder.id = folder.name
            folder.parentID = folder.parentID.flatMap { folderNames[$0] }
            return folder
        }
        copy.studySets = backup.studySets.map { record in
            var record = record
            record.id = ""
            record.folderID = record.folderID.flatMap { folderNames[$0] }
            record.cards = record.cards.map { card in
                var card = card
                card.id = ""
                return card
            }
            return record
        }
        return copy
    }

    @Test func aRestoredLibraryMatchesTheOriginalExactly() throws {
        let sourceResume = temporaryDirectory()
        let targetResume = temporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: sourceResume)
            try? FileManager.default.removeItem(at: targetResume)
        }
        let sourceContainer = ModelContainerFactory.makeContainer(inMemory: true)
        _ = try makeLibrary(in: sourceContainer.mainContext, resumeDirectory: sourceResume)
        let original = try LibraryBackupService.makeBackup(from: sourceContainer.mainContext, resumeDirectory: sourceResume)
        let data = try LibraryBackupService.encode(original)

        let targetContainer = ModelContainerFactory.makeContainer(inMemory: true)
        let targetContext = targetContainer.mainContext
        // Something already in the new library, as the first launch of a release build would add.
        targetContext.insert(StudySet(title: "Vorhanden"))
        try targetContext.save()

        let summary = try LibraryBackupService.restore(
            try LibraryBackupService.decode(data),
            into: targetContext,
            replacingExisting: true,
            resumeDirectory: targetResume
        )

        #expect(summary == .init(folderCount: 2, studySetCount: 2, cardCount: 3))
        let restored = try LibraryBackupService.makeBackup(from: targetContext, resumeDirectory: targetResume)
        #expect(comparable(restored) == comparable(original))
        #expect(try targetContext.fetch(FetchDescriptor<StudySet>()).contains { $0.title == "Vorhanden" } == false)

        // The unfinished session now points at the restored set and cards.
        let restoredSet = try #require(try targetContext.fetch(FetchDescriptor<StudySet>()).first { $0.title == "Lektion 1" })
        let restoredSetID = StableID.string(for: restoredSet.persistentModelID)
        let snapshotURL = targetResume.appendingPathComponent("match-set-\(restoredSetID).json")
        let snapshot = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: snapshotURL))
        let expectedCardIDs = restoredSet.orderedCards.prefix(2).map { StableID.string(for: $0.persistentModelID) }
        #expect(Set(snapshot["playedCardIDs"] ?? []) == Set(expectedCardIDs))
    }

    @Test func addingToALibraryKeepsWhatIsThere() throws {
        let resume = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: resume) }
        let sourceContainer = ModelContainerFactory.makeContainer(inMemory: true)
        _ = try makeLibrary(in: sourceContainer.mainContext, resumeDirectory: resume)
        let backup = try LibraryBackupService.makeBackup(from: sourceContainer.mainContext, resumeDirectory: resume)

        let targetContainer = ModelContainerFactory.makeContainer(inMemory: true)
        let targetContext = targetContainer.mainContext
        targetContext.insert(StudySet(title: "Vorhanden"))
        try LibraryBackupService.restore(backup, into: targetContext, replacingExisting: false, resumeDirectory: temporaryDirectory())

        #expect(try targetContext.fetch(FetchDescriptor<StudySet>()).map(\.title).sorted() == ["Lektion 1", "Lose", "Vorhanden"])
    }

    @Test func backupsFromANewerFormatAreRefused() throws {
        var backup = LibraryBackup(formatVersion: LibraryBackup.currentFormatVersion + 1, exportedAt: .now, folders: [], studySets: [], activityLogs: [], resumeSnapshots: [])
        let data = try LibraryBackupService.encode(backup)
        #expect(throws: LibraryBackupError.self) { try LibraryBackupService.decode(data) }
        backup.formatVersion = LibraryBackup.currentFormatVersion
        #expect(try LibraryBackupService.decode(LibraryBackupService.encode(backup)) == backup)
    }

    @Test func resumeFileNamesFollowTheirSet() {
        #expect(LibraryBackupService.mappedFileName("learn-set-abc.json", using: ["abc": "xyz"]) == "learn-set-xyz.json")
        #expect(LibraryBackupService.mappedFileName("learn-set-gone.json", using: [:]) == nil)
        #expect(LibraryBackupService.mappedFileName("write-review.json", using: [:]) == "write-review.json")
    }
}

@MainActor
struct DuplicateCardTests {
    @Test func aSecondCopyOfTheSampleCardsIsRemovedAndItsProgressKept() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let sampleSet = try #require(SampleDataSeeder.insertSampleSet(into: context))
        let bundledCount = SampleDataSeeder.sampleCardCount
        // A full second copy in another order, as found after two devices' copies met in iCloud.
        let originals = sampleSet.orderedCards
        for (index, original) in originals.enumerated() {
            let copy = Flashcard(term: original.term, definition: original.definition, position: (index + 7) % bundledCount)
            context.insert(copy)
            copy.studySet = sampleSet
            if index == 3 {
                copy.learnStage = .mastered
                copy.isStarred = true
                copy.correctAnswerCount = 5
            }
        }
        try context.save()

        let removedCount = StudySetDeduplicator.removeDuplicateCards(in: context)

        #expect(removedCount == bundledCount)
        #expect(sampleSet.cardList.count == bundledCount)
        #expect(sampleSet.orderedCards.map(\.position) == Array(0..<bundledCount))
        #expect(sampleSet.orderedCards.map(\.term) == originals.map(\.term))
        let studiedCard = sampleSet.orderedCards[3]
        #expect(studiedCard.learnStage == .mastered)
        #expect(studiedCard.isStarred)
        #expect(studiedCard.correctAnswerCount == 5)
        #expect(StudySetDeduplicator.removeDuplicateCards(in: context) == 0)
    }

    @Test func copiesThatCannotBeToldApartAreKept() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let sampleSet = try #require(SampleDataSeeder.insertSampleSet(into: context))
        let first = try #require(sampleSet.orderedCards.first)
        // A second card at the very same place: there is no rule every device would agree on.
        let twin = Flashcard(term: first.term, definition: first.definition, position: first.position)
        context.insert(twin)
        twin.studySet = sampleSet

        #expect(StudySetDeduplicator.removeDuplicateCards(in: context) == 0)
    }

    @Test func userSetsAreNeverTouched() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let studySet = StudySet(title: "Meins")
        context.insert(studySet)
        for position in [0, 1] {
            let card = Flashcard(term: "gleich", definition: "giống", position: position)
            context.insert(card)
            card.studySet = studySet
        }

        #expect(StudySetDeduplicator.removeDuplicateCards(in: context) == 0)
        #expect(studySet.cardList.count == 2)
    }
}
