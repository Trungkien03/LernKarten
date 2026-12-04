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
