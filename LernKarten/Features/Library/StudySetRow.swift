import SwiftUI

/// A study set in the library list, with the same mastered / learning bar as the study set screen.
struct StudySetRow: View {
    let studySet: StudySet

    var body: some View {
        // One pass over the cards: rows are rebuilt often and a folder can hold many sets.
        let counts = studySet.progressCounts

        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(studySet.title)
                .font(.headline)
                .lineLimit(2)
            Label("common.cardCount \(counts.total)", systemImage: "rectangle.stack")
                .labelStyle(CompactLabelStyle())
                .font(.caption)
                .foregroundStyle(.secondary)
            StudyProgressBar(
                segments: [
                    .init(value: counts.mastered, color: .green),
                    .init(value: counts.learning, color: .orange),
                ],
                total: counts.total
            )
        }
        .padding(.vertical, Spacing.xxSmall)
    }
}

/// Icon and title with the tight 4-pt gap used in captions.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.xxSmall) {
            configuration.icon
            configuration.title
        }
    }
}
