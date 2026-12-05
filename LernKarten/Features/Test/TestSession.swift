import Foundation
import Observation

enum TestItem: Identifiable {
    case trueFalse(TrueFalseQuestion)
    case multipleChoice(MultipleChoiceQuestion)
    case matching(MatchingQuestion)
    case written(WrittenQuestion)

    var id: UUID {
        switch self {
        case .trueFalse(let question): question.id
        case .multipleChoice(let question): question.id
        case .matching(let question): question.id
        case .written(let question): question.id
        }
    }

    /// Matching groups count one question per pair.
    var questionCount: Int {
        if case .matching(let question) = self { return question.pairs.count }
        return 1
    }
}

struct TestResult: Equatable {
    let correctCount: Int
    let totalCount: Int

    var percent: Int {
        guard totalCount > 0 else { return 0 }
        return Int((Double(correctCount) / Double(totalCount) * 100).rounded())
    }
}

/// A generated test: questions, the user's answers and grading.
@MainActor
@Observable
final class TestSession {
    let configuration: TestConfiguration
    private(set) var items: [TestItem] = []
    private(set) var result: TestResult?

    var trueFalseAnswers: [UUID: Bool] = [:]
    var multipleChoiceAnswers: [UUID: Int] = [:]
    /// Keyed by `MatchingQuestion.Pair.id`.
    var matchingAnswers: [UUID: String] = [:]
    var writtenAnswers: [UUID: String] = [:]

    init(cards: [Flashcard], configuration: TestConfiguration) {
        self.configuration = configuration
        items = Self.makeItems(from: cards, configuration: configuration)
    }

    var isSubmitted: Bool { result != nil }

    var totalQuestionCount: Int { items.map(\.questionCount).reduce(0, +) }

    var answeredQuestionCount: Int {
        items.map { item in
            switch item {
            case .trueFalse(let question): trueFalseAnswers[question.id] == nil ? 0 : 1
            case .multipleChoice(let question): multipleChoiceAnswers[question.id] == nil ? 0 : 1
            case .matching(let question): question.pairs.filter { matchingAnswers[$0.id] != nil }.count
            case .written(let question): (writtenAnswers[question.id] ?? "").trimmingCharacters(in: .whitespaces).isEmpty ? 0 : 1
            }
        }
        .reduce(0, +)
    }

    /// The question number shown before each item (matching groups span several numbers).
    func firstQuestionNumber(of item: TestItem) -> Int {
        var questionNumber = 1
        for currentItem in items {
            if currentItem.id == item.id { break }
            questionNumber += currentItem.questionCount
        }
        return questionNumber
    }

    // MARK: - Grading

    func submit() {
        guard result == nil else { return }
        let correctCount = items.map { item in
            switch item {
            case .trueFalse(let question): isCorrect(question) ? 1 : 0
            case .multipleChoice(let question): isCorrect(question) ? 1 : 0
            case .matching(let question): question.pairs.filter(isCorrect).count
            case .written(let question): isCorrect(question) ? 1 : 0
            }
        }
        .reduce(0, +)
        result = TestResult(correctCount: correctCount, totalCount: totalQuestionCount)
        recordAnswersOnCards()
    }

    /// Saves every graded answer on its card. Unanswered questions count as mistakes.
    private func recordAnswersOnCards() {
        for item in items {
            switch item {
            case .trueFalse(let question): question.card.recordAnswer(isCorrect: isCorrect(question), in: .test)
            case .multipleChoice(let question): question.card.recordAnswer(isCorrect: isCorrect(question), in: .test)
            case .matching(let question):
                for pair in question.pairs { pair.card.recordAnswer(isCorrect: isCorrect(pair), in: .test) }
            case .written(let question): question.card.recordAnswer(isCorrect: isCorrect(question), in: .test)
            }
        }
    }

    func isCorrect(_ question: TrueFalseQuestion) -> Bool {
        trueFalseAnswers[question.id] == question.isProposedAnswerCorrect
    }

    func isCorrect(_ question: MultipleChoiceQuestion) -> Bool {
        multipleChoiceAnswers[question.id] == question.correctOptionIndex
    }

    func isCorrect(_ pair: MatchingQuestion.Pair) -> Bool {
        matchingAnswers[pair.id] == pair.answer
    }

    func isCorrect(_ question: WrittenQuestion) -> Bool {
        AnswerEvaluator.evaluate(writtenAnswers[question.id] ?? "", expected: question.expectedAnswer) == .correct
    }

    // MARK: - Generation

    private static func makeItems(from cards: [Flashcard], configuration: TestConfiguration) -> [TestItem] {
        let scopedCards = configuration.isStarredOnly ? cards.filter(\.isStarred) : cards
        let selectedCards = Array(scopedCards.shuffled().prefix(configuration.questionCount))
        let questionTypes = TestQuestionType.allCases.filter(configuration.enabledQuestionTypes.contains)
        guard !selectedCards.isEmpty, !questionTypes.isEmpty else { return [] }

        let cardsPerType = splitEvenly(selectedCards, into: questionTypes.count)
        var items: [TestItem] = []

        for (questionType, typeCards) in zip(questionTypes, cardsPerType) {
            switch questionType {
            case .trueFalse:
                items += typeCards.map { card in
                    .trueFalse(QuestionFactory.makeTrueFalse(for: card, direction: configuration.direction, distractorPool: cards))
                }
            case .multipleChoice:
                items += typeCards.map { card in
                    .multipleChoice(QuestionFactory.makeMultipleChoice(for: card, direction: configuration.direction, distractorPool: cards))
                }
            case .matching:
                items += makeMatchingItems(from: typeCards, allCards: cards, direction: configuration.direction)
            case .written:
                items += typeCards.map { card in
                    .written(QuestionFactory.makeWritten(for: card, direction: configuration.direction))
                }
            }
        }
        return items
    }

    private static func makeMatchingItems(from cards: [Flashcard], allCards: [Flashcard], direction: StudyDirection) -> [TestItem] {
        stride(from: 0, to: cards.count, by: TestConfiguration.maximumMatchingGroupSize).map { startIndex in
            let endIndex = min(startIndex + TestConfiguration.maximumMatchingGroupSize, cards.count)
            let groupCards = Array(cards[startIndex..<endIndex])
            // A matching group of one card would be trivial, so ask it as multiple choice instead.
            if groupCards.count == 1, let onlyCard = groupCards.first {
                return .multipleChoice(QuestionFactory.makeMultipleChoice(for: onlyCard, direction: direction, distractorPool: allCards))
            }
            return .matching(QuestionFactory.makeMatching(for: groupCards, direction: direction))
        }
    }

    /// Splits `[1,2,3,4,5]` into 2 parts as `[[1,2,3],[4,5]]`.
    private static func splitEvenly<Element>(_ elements: [Element], into partCount: Int) -> [[Element]] {
        let baseSize = elements.count / partCount
        let remainder = elements.count % partCount
        var parts: [[Element]] = []
        var startIndex = 0
        for partIndex in 0..<partCount {
            let partSize = baseSize + (partIndex < remainder ? 1 : 0)
            parts.append(Array(elements[startIndex..<startIndex + partSize]))
            startIndex += partSize
        }
        return parts
    }
}

#if DEBUG
extension TestSession {
    /// Answers every question correctly except the first one, for screenshots.
    func fillDemoAnswers() {
        for (index, item) in items.enumerated() {
            let answersCorrectly = index != 0
            switch item {
            case .trueFalse(let question):
                trueFalseAnswers[question.id] = answersCorrectly ? question.isProposedAnswerCorrect : !question.isProposedAnswerCorrect
            case .multipleChoice(let question):
                multipleChoiceAnswers[question.id] = answersCorrectly ? question.correctOptionIndex : (question.correctOptionIndex + 1) % max(question.options.count, 1)
            case .matching(let question):
                for pair in question.pairs { matchingAnswers[pair.id] = pair.answer }
            case .written(let question):
                writtenAnswers[question.id] = answersCorrectly ? question.expectedAnswer : "?"
            }
        }
    }
}
#endif
