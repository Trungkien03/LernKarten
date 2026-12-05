import Foundation
import SwiftData

/// One-time fix for progress recorded before every study mode updated card stages:
/// cards that were already answered (Write / Test) or viewed in Flashcards move from
/// "Not studied" to "Learning", and their first-study date is filled in.
enum ProgressMigration {
    private static let didMigrateDefaultsKey = "didMigrateCardProgress.v2"

    @MainActor
    static func migrateIfNeeded(in context: ModelContext, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: didMigrateDefaultsKey) else { return }
        defaults.set(true, forKey: didMigrateDefaultsKey)
        migrate(in: context)
    }

    @MainActor
    static func migrate(in context: ModelContext) {
        let cards = (try? context.fetch(FetchDescriptor<Flashcard>())) ?? []
        for card in cards {
            let wasStudied = card.totalAnswerCount > 0 || card.flashcardViewedAt != nil
            guard wasStudied else { continue }
            if card.learnStage == .notStudied { card.learnStage = .learning }
            if card.flashcardViewedAt != nil, card.flashcardViewCount == 0 { card.flashcardViewCount = 1 }
            if card.firstStudiedAt == nil { card.firstStudiedAt = card.lastStudiedAt ?? card.flashcardViewedAt }
        }
        try? context.save()
    }
}
