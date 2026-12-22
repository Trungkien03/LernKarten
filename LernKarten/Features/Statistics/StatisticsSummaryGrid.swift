import SwiftUI

/// Headline numbers as tiles: mastered share, accuracy, day streak, study time.
struct StatisticsSummaryGrid: View {
    let statistics: StudyStatistics
    let showsStreak: Bool

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: Spacing.small)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Spacing.small) {
            StatisticTile(
                title: String(localized: "learnStage.mastered", bundle: .appLanguage),
                value: statistics.masteredFraction.formatted(.percent.precision(.fractionLength(0)).locale(.appLanguage)),
                detail: String(localized: "statistics.summary.masteredOfTotal \(statistics.count(of: .mastered)) \(statistics.totalCardCount)", bundle: .appLanguage),
                systemImage: "checkmark.seal.fill",
                tint: .green
            )
            StatisticTile(
                title: String(localized: "statistics.accuracy", bundle: .appLanguage),
                value: statistics.accuracy?.formatted(.percent.precision(.fractionLength(0)).locale(.appLanguage)) ?? "—",
                detail: String(localized: "statistics.correctAndWrong \(statistics.correctAnswers) \(statistics.incorrectAnswers)", bundle: .appLanguage),
                systemImage: "target",
                tint: .blue
            )
            if showsStreak {
                StatisticTile(
                    title: String(localized: "statistics.summary.dayStreak", bundle: .appLanguage),
                    value: String(localized: "statistics.summary.dayCount \(statistics.currentDayStreak)", bundle: .appLanguage),
                    detail: String(localized: "statistics.summary.longestStreak \(statistics.longestDayStreak)", bundle: .appLanguage),
                    systemImage: "flame.fill",
                    tint: .orange
                )
                StatisticTile(
                    title: String(localized: "statistics.summary.today", bundle: .appLanguage),
                    value: statistics.todayActivity.studySeconds.studyDurationText,
                    detail: String(localized: "statistics.summary.answersAndViews \(statistics.todayActivity.answers) \(statistics.todayActivity.viewedCards)", bundle: .appLanguage),
                    systemImage: "clock.fill",
                    tint: .purple
                )
            } else {
                StatisticTile(
                    title: String(localized: "statistics.summary.studied", bundle: .appLanguage),
                    value: "\(statistics.studiedCardCount)",
                    detail: String(localized: "statistics.summary.ofCards \(statistics.totalCardCount)", bundle: .appLanguage),
                    systemImage: "book.fill",
                    tint: .orange
                )
                StatisticTile(
                    title: String(localized: "statistics.summary.cardViews", bundle: .appLanguage),
                    value: "\(statistics.flashcardViews)",
                    detail: String(localized: "statistics.summary.answerCount \(statistics.totalAnswers)", bundle: .appLanguage),
                    systemImage: "eye.fill",
                    tint: .purple
                )
            }
        }
    }
}

struct StatisticTile: View {
    let title: String
    let value: String
    let detail: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(tint)
            Text(value)
                .font(.title.bold().monospacedDigit())
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
        .accessibilityElement(children: .combine)
    }
}
