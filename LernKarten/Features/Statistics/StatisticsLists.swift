import SwiftUI

/// Mastered / learning bar for every study set, most recently updated first.
struct StudySetProgressList: View {
    static let collapsedRowCount = 6

    let studySets: [StudySet]
    @State private var isExpanded = false

    var body: some View {
        let visibleSets = isExpanded ? studySets : Array(studySets.prefix(Self.collapsedRowCount))
        VStack(alignment: .leading, spacing: Spacing.small) {
            ForEach(visibleSets) { studySet in
                let cards = studySet.cardList
                let learningCount = cards.filter { $0.learnStage == .learning }.count
                VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                    HStack {
                        Text(studySet.title)
                            .lineLimit(1)
                        Spacer(minLength: Spacing.xSmall)
                        Text("\(studySet.masteredCardCount)/\(cards.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                    StudyProgressBar(
                        segments: [
                            .init(value: studySet.masteredCardCount, color: .green),
                            .init(value: learningCount, color: .orange),
                        ],
                        total: cards.count
                    )
                }
            }
            if studySets.count > Self.collapsedRowCount {
                Button(isExpanded
                       ? String(localized: "common.showLess", bundle: .appLanguage)
                       : String(localized: "statistics.studySets.showAll \(studySets.count)", bundle: .appLanguage)) {
                    withMotionAwareAnimation { isExpanded.toggle() }
                }
                .font(.callout)
            }
        }
    }
}

/// Cards with the lowest accuracy; tapping one opens its own statistics.
struct HardestCardsList: View {
    let cards: [Flashcard]
    let onSelect: (Flashcard) -> Void

    var body: some View {
        if cards.isEmpty {
            Text("statistics.difficultCards.empty")
                .font(.callout)
                .foregroundStyle(.secondary)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    if index > 0 { Divider() }
                    Button { onSelect(card) } label: {
                        HStack(spacing: Spacing.small) {
                            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                                Text(card.term).fontWeight(.medium)
                                Text(card.meaning)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: Spacing.xSmall)
                            VStack(alignment: .trailing, spacing: Spacing.xxSmall / 2) {
                                Text(card.accuracy?.formatted(.percent.precision(.fractionLength(0)).locale(.appLanguage)) ?? "—")
                                    .font(.callout.bold().monospacedDigit())
                                    .foregroundStyle(.red)
                                Text("statistics.correctAndWrong \(card.correctAnswerCount) \(card.incorrectAnswerCount)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, Spacing.xSmall)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
