import Foundation

/// Every study mode records its results on the card itself, so a card's figures
/// (answers, accuracy, streak, views) follow it everywhere and sync through iCloud.
///
/// Stage rules shared by all modes:
/// - any answer (or flipping a flashcard) moves a card out of "Not studied";
/// - `masteryStreak` correct answers in a row make it "Mastered";
/// - a mistake on a mastered card sends it back to "Learning".
extension Flashcard {
    static let masteryStreak = 2

    /// Records one answer. Learn mode manages stages itself (multiple choice → written)
    /// and passes `updatesStage: false`.
    @MainActor
    func recordAnswer(isCorrect: Bool, in mode: StudyMode, updatesStage: Bool = true) {
        if isCorrect {
            correctAnswerCount += 1
            correctStreak += 1
        } else {
            incorrectAnswerCount += 1
            correctStreak = 0
        }
        incrementAnswerCount(for: mode)
        markAsStudied()
        if updatesStage { applyStageRules(isCorrect: isCorrect, in: mode) }

        if let modelContext {
            StudyActivityLog.record(in: modelContext, mode: mode, answers: 1, correctAnswers: isCorrect ? 1 : 0)
        }
    }

    /// "I was right": turns the last recorded mistake into a correct answer.
    @MainActor
    func convertLastAnswerToCorrect(in mode: StudyMode, updatesStage: Bool = true) {
        incorrectAnswerCount = max(0, incorrectAnswerCount - 1)
        correctAnswerCount += 1
        correctStreak += 1
        if updatesStage { applyStageRules(isCorrect: true, in: mode) }
        if let modelContext {
            StudyActivityLog.record(in: modelContext, mode: mode, correctAnswers: 1)
        }
    }

    /// The card came into view in Flashcards.
    @MainActor
    func recordFlashcardView() {
        flashcardViewCount += 1
        flashcardViewedAt = .now
        if let modelContext {
            StudyActivityLog.record(in: modelContext, mode: .flashcards, viewedCards: 1)
        }
    }

    /// Turning a flashcard over to read the answer counts as studying it.
    func recordFlashcardFlip() {
        markAsStudied()
        if learnStage == .notStudied { learnStage = .learning }
    }

    var totalAnswerCount: Int { correctAnswerCount + incorrectAnswerCount }

    /// Share of correct answers, or `nil` before the first answer.
    var accuracy: Double? {
        totalAnswerCount > 0 ? Double(correctAnswerCount) / Double(totalAnswerCount) : nil
    }

    func answerCount(for mode: StudyMode) -> Int {
        switch mode {
        case .flashcards: flashcardAnswerCount
        case .learn: learnAnswerCount
        case .write: writeAnswerCount
        case .match: matchAnswerCount
        case .test: testAnswerCount
        }
    }

    // MARK: - Private

    private func incrementAnswerCount(for mode: StudyMode) {
        switch mode {
        case .flashcards: flashcardAnswerCount += 1
        case .learn: learnAnswerCount += 1
        case .write: writeAnswerCount += 1
        case .match: matchAnswerCount += 1
        case .test: testAnswerCount += 1
        }
    }

    private func markAsStudied() {
        let now = Date.now
        if firstStudiedAt == nil { firstStudiedAt = now }
        lastStudiedAt = now
    }

    private func applyStageRules(isCorrect: Bool, in mode: StudyMode) {
        guard isCorrect else {
            learnStage = .learning
            return
        }
        // Match only shows short meanings side by side, so it never masters a card on its own.
        let canMaster = mode != .match
        if learnStage == .notStudied {
            learnStage = .learning
        } else if learnStage == .learning, canMaster, correctStreak >= Self.masteryStreak {
            learnStage = .mastered
        }
    }
}
