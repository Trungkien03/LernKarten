import Foundation
import SwiftData

/// Inserts the bundled German–Vietnamese vocabulary as a sample study set.
enum SampleDataSeeder {
    private static let resourceName = "SampleVocabulary"
    private static let sampleSetTitle = "Từ vựng tiếng Đức · Lektion 01–62"
    private static let sampleSetSummary = "Bộ từ vựng mẫu Đức – Việt (Lektion 1 đến 62)."
    private static let didSeedDefaultsKey = "didSeedSampleData.v1"

    /// Seeds the sample set on first launch only, so a user who deletes it won't see it again.
    @MainActor
    static func seedIfNeeded(into context: ModelContext, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: didSeedDefaultsKey) else { return }
        defaults.set(true, forKey: didSeedDefaultsKey)

        let existingSetCount = (try? context.fetchCount(FetchDescriptor<StudySet>())) ?? 0
        guard existingSetCount == 0 else { return }
        insertSampleSet(into: context)
    }

    @MainActor
    @discardableResult
    static func insertSampleSet(into context: ModelContext) -> StudySet? {
        guard
            let fileURL = Bundle.main.url(forResource: resourceName, withExtension: "txt"),
            let rawText = try? String(contentsOf: fileURL, encoding: .utf8)
        else { return nil }

        let parsedCards = CardTextParser.parse(rawText, separators: .quizletDefault)
        return StudySetImporter.createStudySet(
            title: sampleSetTitle,
            summary: sampleSetSummary,
            parsedCards: parsedCards,
            in: context
        )
    }
}
