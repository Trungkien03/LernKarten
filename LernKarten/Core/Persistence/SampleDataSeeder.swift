import Foundation
import SwiftData

/// Inserts the bundled German–Vietnamese vocabulary as a sample study set.
enum SampleDataSeeder {
    /// Same on every device, so sample sets created separately can be merged after iCloud sync.
    static let sampleSourceIdentifier = "sample.german-vietnamese.lektion-01-62"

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

    /// Number of cards in the bundled sample; a synced copy with fewer cards is still downloading.
    static var sampleCardCount: Int { sampleCards.count }

    /// The bundled sample cards in their original order.
    static let sampleCards: [ParsedCard] = loadSampleCards()

    private static func loadSampleCards() -> [ParsedCard] {
        guard
            let fileURL = Bundle.main.url(forResource: resourceName, withExtension: "txt"),
            let rawText = try? String(contentsOf: fileURL, encoding: .utf8)
        else { return [] }
        return CardTextParser.parse(rawText, separators: .quizletDefault)
    }

    @MainActor
    @discardableResult
    static func insertSampleSet(into context: ModelContext) -> StudySet? {
        let parsedCards = loadSampleCards()
        guard !parsedCards.isEmpty else { return nil }
        let sampleSet = StudySetImporter.createStudySet(
            title: sampleSetTitle,
            summary: sampleSetSummary,
            parsedCards: parsedCards,
            in: context
        )
        sampleSet.sourceIdentifier = sampleSourceIdentifier
        return sampleSet
    }

    /// Sample sets created before `sourceIdentifier` existed are recognised by their title.
    @MainActor
    static func tagLegacySampleSets(in context: ModelContext) {
        let untaggedSets = (try? context.fetch(FetchDescriptor<StudySet>(
            predicate: #Predicate { $0.sourceIdentifier == nil }
        ))) ?? []
        for studySet in untaggedSets where studySet.title == sampleSetTitle {
            studySet.sourceIdentifier = sampleSourceIdentifier
        }
    }
}
