import SwiftData
import SwiftUI

/// Visual progress tracking: mastery, accuracy, day streak, daily activity,
/// practice per mode, progress per study set and the cards that need the most work.
struct StatisticsView: View {
    let scope: StatisticsScope
    var showsDoneButton = true

    @Environment(\.dismiss) private var dismiss
    @Query private var allCards: [Flashcard]
    @Query(sort: \StudyActivityLog.day) private var logs: [StudyActivityLog]
    @Query(sort: \StudySet.updatedAt, order: .reverse) private var studySets: [StudySet]
    @State private var range: StatisticsRange = .week
    @State private var metric: ActivityMetric = .answers
    @State private var inspectedCard: Flashcard?

    private var cards: [Flashcard] {
        switch scope {
        case .library: allCards
        case .studySet(let studySet): studySet.cardList
        }
    }

    private var isLibraryScope: Bool {
        if case .library = scope { return true }
        return false
    }

    var body: some View {
        let statistics = StudyStatistics(cards: cards, logs: logs, dayCount: range.rawValue)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    if !statistics.hasAnyActivity {
                        emptyHint
                    }
                    StatisticsSummaryGrid(statistics: statistics, showsStreak: isLibraryScope)
                    StatisticsPanel(title: String(localized: "Mức độ ghi nhớ", bundle: .appLanguage), systemImage: "chart.pie") {
                        StageDistributionChart(statistics: statistics)
                    }
                    if isLibraryScope {
                        StatisticsPanel(title: String(localized: "Hoạt động", bundle: .appLanguage), systemImage: "chart.bar.xaxis") {
                            ActivityChartSection(statistics: statistics, range: $range, metric: $metric)
                        }
                    }
                    StatisticsPanel(title: String(localized: "Luyện tập theo chế độ", bundle: .appLanguage), systemImage: "square.grid.2x2") {
                        ModeActivityChart(modeActivity: statistics.modeActivity)
                    }
                    if isLibraryScope, !studySets.isEmpty {
                        StatisticsPanel(title: String(localized: "Tiến độ từng học phần", bundle: .appLanguage), systemImage: "books.vertical") {
                            StudySetProgressList(studySets: studySets)
                        }
                    }
                    StatisticsPanel(title: String(localized: "Thẻ cần ôn thêm", bundle: .appLanguage), systemImage: "exclamationmark.triangle") {
                        HardestCardsList(cards: statistics.hardestCards) { inspectedCard = $0 }
                    }
                }
                .padding(Spacing.medium)
                .frame(maxWidth: ContentWidth.grid)
                .frame(maxWidth: .infinity)
            }
            #if DEBUG
            .defaultScrollAnchor(ScreenshotDemoData.isShowing(.statisticsBottom) ? .bottom : .top)
            #endif
            .background(Color.screenBackground)
            .navigationTitle(scope.title)
            .inlineNavigationTitleDisplay()
            .toolbar {
                if showsDoneButton {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Xong") { dismiss() }
                    }
                }
            }
            .sheet(item: $inspectedCard) { card in
                CardStatisticsView(card: card)
            }
        }
        .macSheetFrame(minWidth: 640, minHeight: 640)
    }

    private var emptyHint: some View {
        Label("Bắt đầu học bằng Thẻ ghi nhớ, Học, Viết, Ghép thẻ hoặc Kiểm tra — số liệu sẽ xuất hiện ở đây.", systemImage: "sparkles")
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(Spacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
    }
}

/// A titled rounded panel used for every chart block.
struct StatisticsPanel<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
    }
}

#Preview {
    StatisticsView(scope: .library)
        .modelContainer(ModelContainerFactory.preview)
}
