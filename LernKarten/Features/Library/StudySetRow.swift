import SwiftUI

/// A study set in the library list, with the same mastered / learning bar as the study set screen.
struct StudySetRow: View {
    let studySet: StudySet

    var body: some View {
        let cards = studySet.cardList

        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(studySet.title)
                .font(.headline)
                .lineLimit(2)
            Label("\(cards.count) thẻ", systemImage: "rectangle.stack")
                .labelStyle(CompactLabelStyle())
                .font(.caption)
                .foregroundStyle(.secondary)
            StudyProgressBar(
                segments: [
                    .init(value: studySet.masteredCardCount, color: .green),
                    .init(value: cards.filter { $0.learnStage == .learning }.count, color: .orange),
                ],
                total: cards.count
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
