import Foundation

/// Tile subtitles such as "Tiếp tục ở vòng 2" for modes with an unfinished session.
enum StudyModeResumeSummary {
    @MainActor
    static func subtitles(for source: StudySource) -> [StudyMode: String] {
        let key = source.resumeKey
        let locale = Locale.appLanguage
        func number(_ value: Int) -> String { value.formatted(.number.locale(locale)) }
        var subtitles: [StudyMode: String] = [:]

        if let resumePoint = FlashcardResumePoint(source: source) {
            subtitles[.flashcards] = String(localized: "Tiếp tục ở thẻ \(number(resumePoint.cardNumber))/\(number(resumePoint.totalCardCount))", bundle: .appLanguage)
        }
        if let roundNumber = LearnSession.savedRoundNumber(resumeKey: key) {
            subtitles[.learn] = String(localized: "Tiếp tục vòng \(roundNumber)", bundle: .appLanguage)
        }
        if let progress = WriteSession.savedProgress(resumeKey: key), progress.answered < progress.total {
            subtitles[.write] = String(localized: "Tiếp tục ở thẻ \(number(progress.answered + 1))/\(number(progress.total))", bundle: .appLanguage)
        }
        let playedCount = min(MatchGame.savedPlayedCardCount(resumeKey: key), source.cards.count)
        if playedCount > 0, playedCount < source.cards.count {
            subtitles[.match] = String(localized: "Đã ghép \(playedCount)/\(source.cards.count) thẻ", bundle: .appLanguage)
        }
        if let progress = TestSession.savedProgress(resumeKey: key) {
            subtitles[.test] = String(localized: "Bài dở: \(progress.answered)/\(progress.total) câu", bundle: .appLanguage)
        }
        return subtitles
    }
}
