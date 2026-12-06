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
///
/// Questions come from a seeded generator, so an unfinished test can be rebuilt exactly
/// and its answers restored when the user comes back.
@MainActor
@Observable
final class TestSession {
    let configuration: TestConfiguration
    private let seed: UInt64
    private let resumeKey: String?
    private(set) var items: [TestItem] = []
    private(set) var result: TestResult?
    /// Card IDs in the order the test was built from, saved so it can be rebuilt.
    fileprivate var cardIDsForResume: [String]?
    fileprivate var resumeKeyForRestored: String?
    fileprivate var isRestoringAnswers = false

    var trueFalseAnswers: [UUID: Bool] = [:] { didSet { saveProgress() } }
    var multipleChoiceAnswers: [UUID: Int] = [:] { didSet { saveProgress() } }
    /// Keyed by `MatchingQuestion.Pair.id`.
    var matchingAnswers: [UUID: String] = [:] { didSet { saveProgress() } }
    var writtenAnswers: [UUID: String] = [:] { didSet { saveProgress() } }

    init(cards: [Flashcard], configuration: TestConfiguration, seed: UInt64 = .random(in: 1...UInt64.max), resumeKey: String? = nil) {
        self.configuration = configuration
        self.seed = seed
        self.resumeKey = resumeKey
        var generator = SeededRandomNumberGenerator(seed: seed)
        items = Self.makeItems(from: cards, configuration: configuration, using: &generator)
        if resumeKey != nil { cardIDsForResume = CardLookup.identifiers(of: cards) }
        saveProgress()
    }

    /// Rebuilds the unfinished test of this source with its answers, or `nil` if there is none.
    static func resumed(cards: [Flashcard], resumeKey: String) -> TestSession? {
        guard let snapshot = StudyResumeStore.load(Snapshot.self, mode: .test, sourceKey: resumeKey) else { return nil }
        // The test is rebuilt from the same cards in the same order, so it only works if none were deleted.
        let lookup = CardLookup(cards)
        let savedCards = lookup.cards(for: snapshot.cardIDs)
        guard savedCards.count == snapshot.cardIDs.count, !savedCards.isEmpty else { return nil }
        let session = TestSession(cards: savedCards, configuration: snapshot.configuration.value, seed: snapshot.seed, resumeKey: nil)
        guard session.items.count == snapshot.itemCount else { return nil }
        session.restoreAnswers(from: snapshot)
        session.cardIDsForResume = snapshot.cardIDs
        session.resumeKeyForRestored = resumeKey
        return session
    }

    /// Drops the saved unfinished test of a source.
    static func discardSavedTest(resumeKey: String) {
        StudyResumeStore.clear(mode: .test, sourceKey: resumeKey)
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
        if let activeResumeKey { StudyResumeStore.clear(mode: .test, sourceKey: activeResumeKey) }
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

    private static func makeItems(
        from cards: [Flashcard],
        configuration: TestConfiguration,
        using generator: inout SeededRandomNumberGenerator
    ) -> [TestItem] {
        let scopedCards = configuration.isStarredOnly ? cards.filter(\.isStarred) : cards
        let selectedCards = Array(scopedCards.shuffled(using: &generator).prefix(configuration.questionCount))
        let questionTypes = TestQuestionType.allCases.filter(configuration.enabledQuestionTypes.contains)
        guard !selectedCards.isEmpty, !questionTypes.isEmpty else { return [] }

        let cardsPerType = splitEvenly(selectedCards, into: questionTypes.count)
        var items: [TestItem] = []

        for (questionType, typeCards) in zip(questionTypes, cardsPerType) {
            switch questionType {
            case .trueFalse:
                items += typeCards.map { card in
                    .trueFalse(QuestionFactory.makeTrueFalse(for: card, direction: configuration.direction, distractorPool: cards, using: &generator))
                }
            case .multipleChoice:
                items += typeCards.map { card in
                    .multipleChoice(QuestionFactory.makeMultipleChoice(for: card, direction: configuration.direction, distractorPool: cards, using: &generator))
                }
            case .matching:
                items += makeMatchingItems(from: typeCards, allCards: cards, direction: configuration.direction, using: &generator)
            case .written:
                items += typeCards.map { card in
                    .written(QuestionFactory.makeWritten(for: card, direction: configuration.direction))
                }
            }
        }
        return items
    }

    private static func makeMatchingItems(
        from cards: [Flashcard],
        allCards: [Flashcard],
        direction: StudyDirection,
        using generator: inout SeededRandomNumberGenerator
    ) -> [TestItem] {
        var items: [TestItem] = []
        for startIndex in stride(from: 0, to: cards.count, by: TestConfiguration.maximumMatchingGroupSize) {
            let endIndex = min(startIndex + TestConfiguration.maximumMatchingGroupSize, cards.count)
            let groupCards = Array(cards[startIndex..<endIndex])
            // A matching group of one card would be trivial, so ask it as multiple choice instead.
            if groupCards.count == 1, let onlyCard = groupCards.first {
                items.append(.multipleChoice(QuestionFactory.makeMultipleChoice(for: onlyCard, direction: direction, distractorPool: allCards, using: &generator)))
            } else {
                items.append(.matching(QuestionFactory.makeMatching(for: groupCards, direction: direction, using: &generator)))
            }
        }
        return items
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

// MARK: - Resume

extension TestSession {
    struct CodableConfiguration: Codable {
        var questionCount: Int
        var direction: String
        var questionTypes: [String]
        var isStarredOnly: Bool

        init(_ configuration: TestConfiguration) {
            questionCount = configuration.questionCount
            direction = configuration.direction.rawValue
            questionTypes = configuration.enabledQuestionTypes.map(\.rawValue).sorted()
            isStarredOnly = configuration.isStarredOnly
        }

        @MainActor
        var value: TestConfiguration {
            var configuration = TestConfiguration()
            configuration.questionCount = questionCount
            configuration.direction = StudyDirection(rawValue: direction) ?? configuration.direction
            configuration.enabledQuestionTypes = Set(questionTypes.compactMap(TestQuestionType.init(rawValue:)))
            configuration.isStarredOnly = isStarredOnly
            return configuration
        }
    }

    /// Answers are stored by question position, because question IDs are new on every rebuild.
    struct Snapshot: Codable {
        var seed: UInt64
        var configuration: CodableConfiguration
        var cardIDs: [String]
        var itemCount: Int
        var trueFalseAnswers: [Int: Bool]
        var multipleChoiceAnswers: [Int: Int]
        /// "item-pair" → chosen answer.
        var matchingAnswers: [String: String]
        var writtenAnswers: [Int: String]
    }

    /// Number of answered questions in the saved unfinished test of a source, if any.
    static func savedProgress(resumeKey: String) -> (answered: Int, total: Int)? {
        guard let snapshot = StudyResumeStore.load(Snapshot.self, mode: .test, sourceKey: resumeKey) else { return nil }
        let answered = snapshot.trueFalseAnswers.count + snapshot.multipleChoiceAnswers.count
            + snapshot.matchingAnswers.count + snapshot.writtenAnswers.values.filter { !$0.isEmpty }.count
        return (answered, min(snapshot.configuration.questionCount, snapshot.cardIDs.count))
    }

    fileprivate var activeResumeKey: String? { resumeKey ?? resumeKeyForRestored }

    func saveProgress() {
        guard let activeResumeKey, result == nil, !items.isEmpty, !isRestoringAnswers else { return }
        var snapshot = Snapshot(
            seed: seed,
            configuration: CodableConfiguration(configuration),
            cardIDs: cardIDsForResume ?? [],
            itemCount: items.count,
            trueFalseAnswers: [:],
            multipleChoiceAnswers: [:],
            matchingAnswers: [:],
            writtenAnswers: [:]
        )
        for (index, item) in items.enumerated() {
            switch item {
            case .trueFalse(let question): snapshot.trueFalseAnswers[index] = trueFalseAnswers[question.id]
            case .multipleChoice(let question): snapshot.multipleChoiceAnswers[index] = multipleChoiceAnswers[question.id]
            case .matching(let question):
                for (pairIndex, pair) in question.pairs.enumerated() {
                    if let answer = matchingAnswers[pair.id] { snapshot.matchingAnswers["\(index)-\(pairIndex)"] = answer }
                }
            case .written(let question): snapshot.writtenAnswers[index] = writtenAnswers[question.id]
            }
        }
        StudyResumeStore.save(snapshot, mode: .test, sourceKey: activeResumeKey)
    }

    fileprivate func restoreAnswers(from snapshot: Snapshot) {
        isRestoringAnswers = true
        defer { isRestoringAnswers = false }
        for (index, item) in items.enumerated() {
            switch item {
            case .trueFalse(let question): trueFalseAnswers[question.id] = snapshot.trueFalseAnswers[index]
            case .multipleChoice(let question): multipleChoiceAnswers[question.id] = snapshot.multipleChoiceAnswers[index]
            case .matching(let question):
                for (pairIndex, pair) in question.pairs.enumerated() {
                    matchingAnswers[pair.id] = snapshot.matchingAnswers["\(index)-\(pairIndex)"]
                }
            case .written(let question): writtenAnswers[question.id] = snapshot.writtenAnswers[index]
            }
        }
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
