import Foundation
import SwiftData
import Testing
@testable import LernKarten

@MainActor
struct LibraryOrganizerTests {
    @Test func buildsNestedFoldersAndCountsSetsRecursively() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let german = LibraryOrganizer.createFolder(named: "Tiếng Đức", in: nil, context: context)
        let levelA1 = LibraryOrganizer.createFolder(named: "A1", in: german, context: context)
        let firstSet = StudySet(title: "Lektion 1")
        let secondSet = StudySet(title: "Lektion 2")
        context.insert(firstSet)
        context.insert(secondSet)

        LibraryOrganizer.move(firstSet, to: german)
        LibraryOrganizer.move(secondSet, to: levelA1)

        #expect(levelA1.path == "Tiếng Đức / A1")
        #expect(german.totalStudySetCount == 2)
        #expect(levelA1.totalStudySetCount == 1)
    }

    @Test func refusesToMoveAFolderIntoItsOwnSubfolder() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let parent = LibraryOrganizer.createFolder(named: "Cha", in: nil, context: context)
        let child = LibraryOrganizer.createFolder(named: "Con", in: parent, context: context)

        #expect(throws: LibraryOrganizer.MoveError.folderIntoItself) {
            try LibraryOrganizer.move(parent, to: child)
        }
        #expect(throws: LibraryOrganizer.MoveError.folderIntoItself) {
            try LibraryOrganizer.move(parent, to: parent)
        }
        let destinations = LibraryOrganizer.moveDestinations(excluding: parent, context: context)
        #expect(destinations.isEmpty)
    }

    @Test func deletingAFolderKeepsItsContent() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let parent = LibraryOrganizer.createFolder(named: "Cha", in: nil, context: context)
        let doomed = LibraryOrganizer.createFolder(named: "Xóa", in: parent, context: context)
        let nested = LibraryOrganizer.createFolder(named: "Bên trong", in: doomed, context: context)
        let studySet = StudySet(title: "Giữ lại")
        context.insert(studySet)
        LibraryOrganizer.move(studySet, to: doomed)

        LibraryOrganizer.deleteFolder(doomed, context: context)
        try context.save()

        #expect(studySet.folder === parent)
        #expect(nested.parent === parent)
        #expect(try context.fetch(FetchDescriptor<StudySet>()).count == 1)
    }
}

@MainActor
struct FlashcardMemoryTests {
    @Test func resumesAtTheSameCardInTheSameShuffledOrder() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let studySet = try #require(SampleDataSeeder.insertSampleSet(into: container.mainContext))
        studySet.flashcardShuffleSeed = 42

        let firstSession = FlashcardDeck(studySet: studySet)
        for _ in 0..<10 { firstSession.goToNextCard() }
        let cardOnScreen = try #require(firstSession.currentCard)

        let secondSession = FlashcardDeck(studySet: studySet)
        #expect(secondSession.isShuffled)
        #expect(secondSession.currentIndex == 10)
        #expect(secondSession.currentCard === cardOnScreen)
        #expect(secondSession.resumedCardNumber == 11)
        #expect(studySet.flashcardViewedCount == 11)
    }

    @Test func restartAndClearHistoryStartOver() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let studySet = try #require(SampleDataSeeder.insertSampleSet(into: container.mainContext))
        let deck = FlashcardDeck(studySet: studySet)
        deck.goToNextCard()
        deck.goToNextCard()

        deck.clearHistory()

        #expect(deck.currentIndex == 0)
        #expect(studySet.flashcardViewedCount == 1)
        #expect(FlashcardResumePoint(studySet: studySet) == nil)
    }
}

@MainActor
struct BundledContentTests {
    @Test func germanPackInstallsIntoItsFolderOnce() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let pack = try #require(BundledContent.packs.first { $0.folderName == "Tiếng Đức theo chủ đề" })
        #expect(pack.studySets.count == 35)

        let folder = BundledContent.install(pack, into: context)
        BundledContent.install(pack, into: context)

        #expect(try context.fetch(FetchDescriptor<StudyFolder>()).count == 1)
        #expect(folder.studySetList.count == 35)
        #expect(folder.sortedStudySets.first?.title == "1 - Introducing yourself")
        #expect(folder.sortedStudySets.last?.title == "35 - At the doctor's")
        let firstSet = try #require(folder.sortedStudySets.first)
        #expect(firstSet.cardList.count == 15)
        #expect(firstSet.orderedCards.first?.exampleSentence == "Wie schreibt man Ihren Namen?")
    }

    /// A device that installed the first version (15 sets, old folder name) gets the new sets and name once.
    @Test func olderPackInstallIsUpgraded() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let pack = try #require(BundledContent.packs.first)
        let defaults = try #require(UserDefaults(suiteName: "BundledContentTests.upgrade"))
        defaults.removePersistentDomain(forName: "BundledContentTests.upgrade")
        defaults.set(true, forKey: "didInstallPack." + pack.folderIdentifier)

        let oldFolder = LibraryOrganizer.createFolder(named: "Deutschtrainer", in: nil, context: context)
        oldFolder.sourceIdentifier = pack.folderIdentifier
        let oldSet = StudySetImporter.createStudySet(title: pack.studySets[0].title, parsedCards: pack.studySets[0].cards, in: context)
        oldSet.sourceIdentifier = pack.studySets[0].identifier
        oldSet.folder = oldFolder

        BundledContent.installPacksIfNeeded(into: context, defaults: defaults)
        BundledContent.installPacksIfNeeded(into: context, defaults: defaults)

        #expect(oldFolder.name == "Tiếng Đức theo chủ đề")
        #expect(oldFolder.studySetList.count == 35)
        #expect(try context.fetch(FetchDescriptor<StudyFolder>()).count == 1)
    }

    @Test func renamedPackFolderKeepsTheUsersName() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let pack = try #require(BundledContent.packs.first)
        let folder = LibraryOrganizer.createFolder(named: "Tiếng Đức của tôi", in: nil, context: context)
        folder.sourceIdentifier = pack.folderIdentifier

        BundledContent.install(pack, into: context)

        #expect(folder.name == "Tiếng Đức của tôi")
    }

    @Test func foldersCreatedOnTwoDevicesAreMerged() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let pack = try #require(BundledContent.packs.first)

        let firstDeviceFolder = BundledContent.install(pack, into: context)
        firstDeviceFolder.createdAt = .distantPast
        // A second device's copy arriving through iCloud.
        let secondDeviceFolder = LibraryOrganizer.createFolder(named: pack.folderName, in: nil, context: context)
        secondDeviceFolder.sourceIdentifier = pack.folderIdentifier
        let extraSet = StudySet(title: "Của máy kia")
        context.insert(extraSet)
        extraSet.folder = secondDeviceFolder

        StudySetDeduplicator.mergeDuplicates(in: context)

        let folders = try context.fetch(FetchDescriptor<StudyFolder>())
        #expect(folders.count == 1)
        #expect(extraSet.folder === firstDeviceFolder)
    }

    @Test func definitionVoiceFollowsTheDefinitionLanguage() {
        #expect(LanguageDetector.definitionSpeechLanguage(of: "Xin chào! (thân mật)") == .vietnamese)
        #expect(LanguageDetector.definitionSpeechLanguage(of: "Could you please repeat that?") == .english)
    }
}

@MainActor
struct CardTransferTests {
    @Test func movingCardsKeepsProgressAndCopyingStartsFresh() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let source = StudySet(title: "Nguồn")
        let destination = StudySet(title: "Đích")
        context.insert(source)
        context.insert(destination)
        let learnedCard = Flashcard(term: "der Hund", definition: "con chó", position: 0, isStarred: true)
        learnedCard.studySet = source
        learnedCard.learnStage = .mastered
        let otherCard = Flashcard(term: "die Katze", definition: "con mèo", position: 1)
        otherCard.studySet = source

        LibraryOrganizer.copy([learnedCard], to: destination, context: context)
        #expect(destination.cardList.count == 1)
        #expect(destination.cardList.first?.learnStage == .notStudied)
        #expect(destination.cardList.first?.isStarred == true)
        #expect(source.cardList.count == 2)

        let movedCount = LibraryOrganizer.move([learnedCard, otherCard], to: destination)
        #expect(movedCount == 2)
        #expect(source.cardList.isEmpty)
        #expect(learnedCard.learnStage == .mastered)
        #expect(Set(destination.orderedCards.map(\.position)).count == 3)
    }

    @Test func duplicatingASetCopiesCardsIntoTheSameFolder() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let folder = LibraryOrganizer.createFolder(named: "A1", in: nil, context: context)
        let original = LibraryOrganizer.createStudySet(named: "Lektion 1", in: folder, context: context)
        let card = Flashcard(term: "eins", definition: "một", position: 0)
        card.studySet = original

        let copy = LibraryOrganizer.duplicate(original, context: context)

        #expect(copy.folder === folder)
        #expect(copy.cardList.count == 1)
        #expect(copy !== original)
        #expect(original.cardList.count == 1)
    }
}
