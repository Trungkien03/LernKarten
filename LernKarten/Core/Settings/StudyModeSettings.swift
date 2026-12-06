import Foundation

/// Default options for Learn, Write, Match and Test, set once in Settings.
/// Each session starts from these values; options changed inside a session apply to that session only.
enum StudyModeSettings {
    enum Keys {
        static let learnDirection = "settings.learn.direction"
        static let learnMultipleChoice = "settings.learn.isMultipleChoiceEnabled"
        static let learnWritten = "settings.learn.isWrittenEnabled"
        static let writeDirection = "settings.write.direction"
        static let writeShuffle = "settings.write.isShuffled"
        static let writeAcceptsAlmostCorrect = "settings.write.acceptsAlmostCorrect"
        static let matchPairCount = "settings.match.pairCount"
        static let matchHasPenalty = "settings.match.hasPenalty"
        static let testDirection = "settings.test.direction"
        static let testQuestionCount = "settings.test.questionCount"
        static let testQuestionTypes = "settings.test.questionTypes"

        static let all = [learnDirection, learnMultipleChoice, learnWritten, writeDirection, writeShuffle,
                          writeAcceptsAlmostCorrect, matchPairCount, matchHasPenalty, testDirection,
                          testQuestionCount, testQuestionTypes]
    }

    enum Defaults {
        static let matchPairCount = 6
        static let matchPairCountRange = 3...10
        static let testQuestionCount = TestConfiguration.defaultQuestionCount
        static let testQuestionCountRange = 5...100
        static let testQuestionTypes: Set<TestQuestionType> = [.multipleChoice, .matching, .written]
    }

    private static var defaults: UserDefaults { .standard }

    // MARK: - Learn

    static var learnOptions: LearnOptions {
        var options = LearnOptions()
        options.direction = direction(forKey: Keys.learnDirection)
        options.isMultipleChoiceEnabled = bool(forKey: Keys.learnMultipleChoice, default: true)
        options.isWrittenEnabled = bool(forKey: Keys.learnWritten, default: true)
        if !options.hasAnyQuestionType { options.isMultipleChoiceEnabled = true }
        options.roundSize = AppSettings.learnRoundSize
        return options
    }

    // MARK: - Write

    static var writeDirection: StudyDirection { direction(forKey: Keys.writeDirection) }
    static var isWriteShuffled: Bool { bool(forKey: Keys.writeShuffle, default: AppSettings.isShuffleByDefaultEnabled) }
    /// Counts an answer with a small typo as correct instead of asking "I was right?".
    static var writeAcceptsAlmostCorrect: Bool { bool(forKey: Keys.writeAcceptsAlmostCorrect, default: false) }

    // MARK: - Match

    static var matchPairCount: Int {
        let storedValue = defaults.integer(forKey: Keys.matchPairCount)
        return Defaults.matchPairCountRange.contains(storedValue) ? storedValue : Defaults.matchPairCount
    }

    static var matchHasPenalty: Bool { bool(forKey: Keys.matchHasPenalty, default: true) }

    // MARK: - Test

    static var testConfiguration: TestConfiguration {
        var configuration = TestConfiguration()
        configuration.direction = direction(forKey: Keys.testDirection)
        let storedCount = defaults.integer(forKey: Keys.testQuestionCount)
        configuration.questionCount = Defaults.testQuestionCountRange.contains(storedCount) ? storedCount : Defaults.testQuestionCount
        configuration.enabledQuestionTypes = testQuestionTypes
        return configuration
    }

    static var testQuestionTypes: Set<TestQuestionType> {
        guard let rawValues = defaults.stringArray(forKey: Keys.testQuestionTypes) else { return Defaults.testQuestionTypes }
        let types = Set(rawValues.compactMap(TestQuestionType.init(rawValue:)))
        return types.isEmpty ? Defaults.testQuestionTypes : types
    }

    static func setTestQuestionTypes(_ types: Set<TestQuestionType>) {
        defaults.set(types.map(\.rawValue).sorted(), forKey: Keys.testQuestionTypes)
    }

    static func resetAll() {
        Keys.all.forEach(defaults.removeObject(forKey:))
    }

    // MARK: - Helpers

    /// A mode without its own direction follows the general "answer with" setting.
    private static func direction(forKey key: String) -> StudyDirection {
        defaults.string(forKey: key).flatMap(StudyDirection.init(rawValue:)) ?? AppSettings.defaultStudyDirection
    }

    private static func bool(forKey key: String, default defaultValue: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultValue
    }
}
