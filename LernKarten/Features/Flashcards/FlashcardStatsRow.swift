import SwiftUI

/// Small figures under the Flashcards progress bar: how much has been seen and what is left.
struct FlashcardStatsRow: View {
    let viewedCardCount: Int
    let totalCardCount: Int
    let remainingCardCount: Int
    let previousSessionDate: Date?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.medium) { statItems }
            VStack(alignment: .leading, spacing: Spacing.xxSmall) { statItems }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var statItems: some View {
        Label {
            Text("flashcards.stats.seen \(viewedCardCount.formatted(.number.locale(.appLanguage))) \(totalCardCount.formatted(.number.locale(.appLanguage)))")
                .contentTransition(.numericText())
        } icon: {
            Image(systemName: "eye")
        }
        Label {
            Text("flashcards.stats.timeLeft \(remainingCardCount.formatted(.number.locale(.appLanguage)))")
                .contentTransition(.numericText())
        } icon: {
            Image(systemName: "arrow.forward.circle")
        }
        if let previousSessionDate {
            Label {
                Text(previousSessionDate, format: .relative(presentation: .named))
            } icon: {
                Image(systemName: "clock")
            }
        }
    }
}
