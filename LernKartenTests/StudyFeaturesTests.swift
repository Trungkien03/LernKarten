import Foundation
import SwiftData
import Testing
@testable import LernKarten

struct MultiSetTextParserTests {
    @Test func titleLinesStartNewSets() {
        let text = """
        # Lektion 1
        der Hund\tcon chó
        die Katze\tcon mèo

        ## Lektion 2
        das Haus\tngôi nhà
        """
        let sets = MultiSetTextParser.parse(text, separators: .quizletDefault)

        #expect(sets.map(\.title) == ["Lektion 1", "Lektion 2"])
        #expect(sets.map(\.cards.count) == [2, 1])
        #expect(sets[1].cards.first == ParsedCard(term: "das Haus", definition: "ngôi nhà"))
    }

    @Test func textWithoutTitlesIsOneUntitledSet() {
        let sets = MultiSetTextParser.parse("a\tb\nc\td", separators: .quizletDefault)

        #expect(sets.count == 1)
        #expect(sets[0].title == nil)
        #expect(sets[0].cards.count == 2)
    }

    @Test func cardsBeforeTheFirstTitleKeepTheirOwnSet() {
        let sets = MultiSetTextParser.parse("a\tb\n# Zwei\nc\td", separators: .quizletDefault)

        #expect(sets.map(\.title) == [nil, "Zwei"])
    }

    @Test func emptyTitledSetsAreDropped() {
        let sets = MultiSetTextParser.parse("# Leer\n\n# Voll\na\tb", separators: .quizletDefault)

        #expect(sets.map(\.title) == ["Voll"])
    }

    @Test func onlyShortHeadingMarksCountAsTitles() {
        #expect(MultiSetTextParser.title(inHeaderLine: "  ### Drei ") == "Drei")
        #expect(MultiSetTextParser.title(inHeaderLine: "#### Vier") == nil)
        #expect(MultiSetTextParser.title(inHeaderLine: "#") == nil)
        #expect(MultiSetTextParser.title(inHeaderLine: "C# Sprache") == nil)
    }

    @Test func combinedFilesParseBackIntoOneSetPerFile() {
        let text = MultiSetTextParser.combine([("datei eins", "a\tb\n"), ("datei zwei", "c\td\ne\tf")])
        let sets = MultiSetTextParser.parse(text, separators: .quizletDefault)

        #expect(sets.map(\.title) == ["datei eins", "datei zwei"])
        #expect(sets.map(\.cards.count) == [1, 2])
    }
}

@MainActor
struct LibraryBatchTests {
    @Test func movingSeveralItemsKeepsChildrenInsideTheirFolder() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let source = LibraryOrganizer.createFolder(named: "Quelle", in: nil, context: context)
        let destination = LibraryOrganizer.createFolder(named: "Ziel", in: nil, context: context)
        let insideSet = StudySet(title: "Drinnen")
        let looseSet = StudySet(title: "Lose")
        context.insert(insideSet)
        context.insert(looseSet)
        LibraryOrganizer.move(insideSet, to: source)

        let result = LibraryOrganizer.move(folders: [source], studySets: [insideSet, looseSet], to: destination)

        #expect(result.movedCount == 2)
        #expect(result.skippedFolders.isEmpty)
        #expect(source.parent === destination)
        #expect(insideSet.folder === source)
        #expect(looseSet.folder === destination)
    }

    @Test func aFolderCannotBeMovedIntoItselfInABatch() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let parent = LibraryOrganizer.createFolder(named: "Eltern", in: nil, context: context)
        let child = LibraryOrganizer.createFolder(named: "Kind", in: parent, context: context)
        let other = LibraryOrganizer.createFolder(named: "Andere", in: nil, context: context)

        let result = LibraryOrganizer.move(folders: [parent, other], studySets: [], to: child)

        #expect(result.skippedFolders.map(\.name) == ["Eltern"])
        #expect(other.parent === child)
        #expect(parent.parent == nil)
    }

    @Test func deletingSeveralItemsKeepsUnselectedContent() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let outer = LibraryOrganizer.createFolder(named: "Außen", in: nil, context: context)
        let inner = LibraryOrganizer.createFolder(named: "Innen", in: outer, context: context)
        let doomedSet = StudySet(title: "Weg")
        let keptSet = StudySet(title: "Bleibt")
        context.insert(doomedSet)
        context.insert(keptSet)
        LibraryOrganizer.move(doomedSet, to: inner)
        LibraryOrganizer.move(keptSet, to: inner)

        LibraryOrganizer.delete(folders: [outer, inner], studySets: [doomedSet], context: context)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<StudyFolder>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StudySet>()).map(\.title) == ["Bleibt"])
        #expect(keptSet.folder == nil)
    }
}

@MainActor
struct StudyResumeTests {
    private func makeSet(cardCount: Int, in context: ModelContext) -> StudySet {
        let studySet = StudySet(title: "Resume")
        context.insert(studySet)
        for index in 0..<cardCount {
            let card = Flashcard(term: "Wort \(index)", definition: "nghĩa \(index)", position: index)
            card.studySet = studySet
        }
        try? context.save()
        return studySet
    }

    @Test func writeContinuesAtTheNextUnansweredCard() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let studySet = makeSet(cardCount: 4, in: context)
        let key = "test-\(UUID().uuidString)"
        defer { StudyResumeStore.clear(mode: .write, sourceKey: key) }

        let firstSession = WriteSession(cards: studySet.orderedCards, direction: .definitionToTerm, isShuffled: true, resumeKey: key)
        for _ in 0..<2 {
            let card = try! #require(firstSession.currentCard)
            firstSession.answerText = firstSession.direction.answer(for: card)
            firstSession.submitAnswer()
            firstSession.continueToNextCard()
        }
        let expectedCard = firstSession.currentCard

        let resumedSession = WriteSession(cards: studySet.orderedCards, direction: .termToDefinition, isShuffled: false, resumeKey: key)

        #expect(resumedSession.currentIndex == 2)
        #expect(resumedSession.resumedCardNumber == 3)
        #expect(resumedSession.direction == .definitionToTerm)
        #expect(resumedSession.currentCard === expectedCard)
        #expect(resumedSession.correctCards.count == 2)
        #expect(WriteSession.savedProgress(resumeKey: key)?.answered == 2)
    }

    @Test func aFinishedWriteRoundStartsFresh() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let studySet = makeSet(cardCount: 2, in: context)
        let key = "test-\(UUID().uuidString)"
        defer { StudyResumeStore.clear(mode: .write, sourceKey: key) }

        let session = WriteSession(cards: studySet.orderedCards, resumeKey: key)
        while let card = session.currentCard, session.phase != .roundSummary {
            session.answerText = session.direction.answer(for: card)
            session.submitAnswer()
            session.continueToNextCard()
        }

        #expect(WriteSession.savedProgress(resumeKey: key) == nil)
        #expect(WriteSession(cards: studySet.orderedCards, resumeKey: key).resumedCardNumber == nil)
    }

    @Test func anUnfinishedTestIsRebuiltWithItsAnswers() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let studySet = makeSet(cardCount: 8, in: context)
        let key = "test-\(UUID().uuidString)"
        defer { TestSession.discardSavedTest(resumeKey: key) }
        var configuration = TestConfiguration()
        configuration.questionCount = 6
        configuration.enabledQuestionTypes = [.multipleChoice, .written]

        let session = TestSession(cards: studySet.orderedCards, configuration: configuration, resumeKey: key)
        var answeredQuestion: MultipleChoiceQuestion?
        for item in session.items {
            if case .multipleChoice(let question) = item {
                session.multipleChoiceAnswers[question.id] = question.correctOptionIndex
                answeredQuestion = question
                break
            }
        }
        let question = try #require(answeredQuestion)

        let resumed = try #require(TestSession.resumed(cards: studySet.orderedCards, resumeKey: key))

        #expect(resumed.items.count == session.items.count)
        #expect(resumed.answeredQuestionCount == 1)
        let resumedQuestion = resumed.items.compactMap { item -> MultipleChoiceQuestion? in
            if case .multipleChoice(let question) = item { return question }
            return nil
        }.first { $0.card === question.card }
        #expect(resumedQuestion?.options == question.options)

        resumed.submit()
        #expect(TestSession.resumed(cards: studySet.orderedCards, resumeKey: key) == nil)
    }

    @Test func matchGamesWorkThroughTheWholeDeck() {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let studySet = makeSet(cardCount: 10, in: context)
        let key = "test-\(UUID().uuidString)"
        defer { StudyResumeStore.clear(mode: .match, sourceKey: key) }

        let game = MatchGame(cards: studySet.orderedCards, pairCount: 4, hasPenalty: false, resumeKey: key)
        var seenTerms: Set<String> = []
        for _ in 0..<3 {
            game.start()
            seenTerms.formUnion(game.tiles.filter(\.isTerm).map(\.text))
            playToTheEnd(game)
        }

        #expect(seenTerms.count == 10)
        #expect(game.playedCardCount == 10)
        // A new game object for the same source remembers the pass.
        #expect(MatchGame(cards: studySet.orderedCards, pairCount: 4, resumeKey: key).playedCardCount == 10)
    }

    private func playToTheEnd(_ game: MatchGame) {
        let tilesByPair = Dictionary(grouping: game.tiles, by: \.pairID)
        for tiles in tilesByPair.values {
            tiles.forEach(game.select)
        }
    }
}

@MainActor
@Suite(.serialized)
struct StudyModeSettingsTests {
    @Test func storedValuesOutsideTheirRangeFallBackToDefaults() {
        defer { StudyModeSettings.resetAll() }
        UserDefaults.standard.set(99, forKey: StudyModeSettings.Keys.matchPairCount)
        UserDefaults.standard.set(1, forKey: StudyModeSettings.Keys.testQuestionCount)

        #expect(StudyModeSettings.matchPairCount == StudyModeSettings.Defaults.matchPairCount)
        #expect(StudyModeSettings.testConfiguration.questionCount == StudyModeSettings.Defaults.testQuestionCount)
    }

    @Test func modeSettingsShapeNewSessions() {
        defer { StudyModeSettings.resetAll() }
        UserDefaults.standard.set(StudyDirection.definitionToTerm.rawValue, forKey: StudyModeSettings.Keys.testDirection)
        UserDefaults.standard.set(false, forKey: StudyModeSettings.Keys.learnMultipleChoice)
        UserDefaults.standard.set(false, forKey: StudyModeSettings.Keys.learnWritten)
        StudyModeSettings.setTestQuestionTypes([.trueFalse])

        #expect(StudyModeSettings.testConfiguration.direction == .definitionToTerm)
        #expect(StudyModeSettings.testConfiguration.enabledQuestionTypes == [.trueFalse])
        // Turning off both Learn question types would leave nothing to ask.
        #expect(StudyModeSettings.learnOptions.hasAnyQuestionType)

        StudyModeSettings.resetAll()
        #expect(StudyModeSettings.testQuestionTypes == StudyModeSettings.Defaults.testQuestionTypes)
    }
}
