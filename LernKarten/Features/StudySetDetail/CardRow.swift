import SwiftUI

/// One card in the Browse list: term, meaning, example, star and pronunciation.
struct CardRow: View {
    @Bindable var card: Flashcard

    @State private var starToggleCount = 0

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.small) {
            Circle()
                .fill(card.learnStage.tintColor)
                .frame(width: 8, height: 8)
                .padding(.top, Spacing.xSmall - 1)
                .accessibilityLabel(card.learnStage.title)

            VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                Text(card.term)
                    .font(.body.weight(.semibold))
                Text(card.meaning)
                    .foregroundStyle(.secondary)
                if let exampleSentence = card.exampleSentence {
                    Text(exampleSentence)
                        .font(.caption)
                        .italic()
                        .foregroundStyle(.tertiary)
                        .padding(.top, Spacing.xxSmall / 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)

            HStack(spacing: 0) {
                SpeakButton(text: card.term)
                    .frame(width: HitTarget.minimum, height: HitTarget.minimum)
                Button {
                    card.isStarred.toggle()
                    starToggleCount += 1
                } label: {
                    Image(systemName: card.isStarred ? "star.fill" : "star")
                        .foregroundStyle(card.isStarred ? .yellow : .secondary)
                        .symbolEffect(.bounce, value: starToggleCount)
                        .frame(width: HitTarget.minimum, height: HitTarget.minimum)
                        .contentShape(Rectangle())
                        .accessibilityLabel(card.isStarred ? String(localized: "card.action.removeFromReview", bundle: .appLanguage) : String(localized: "card.action.addToReview", bundle: .appLanguage))
                }
                .buttonStyle(.borderless)
                .hapticFeedback(.selection, trigger: starToggleCount)
            }
            .padding(.vertical, -Spacing.small)
        }
        .padding(.vertical, Spacing.xxSmall)
    }
}
