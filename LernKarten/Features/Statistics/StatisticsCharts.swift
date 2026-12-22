import Charts
import SwiftUI

/// Donut of Not studied / Learning / Mastered with a legend.
struct StageDistributionChart: View {
    let statistics: StudyStatistics

    var body: some View {
        HStack(spacing: Spacing.large) {
            Chart(LearnStage.allCases, id: \.self) { stage in
                SectorMark(
                    angle: .value(Text("statistics.chart.cardCount"), statistics.count(of: stage)),
                    innerRadius: .ratio(0.62),
                    angularInset: 1.5
                )
                .cornerRadius(4)
                .foregroundStyle(stage.chartColor)
            }
            .chartBackground { _ in
                VStack(spacing: 0) {
                    Text(statistics.masteredFraction.formatted(.percent.precision(.fractionLength(0)).locale(.appLanguage)))
                        .font(.title2.bold().monospacedDigit())
                    Text("statistics.chart.mastered")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)

            VStack(alignment: .leading, spacing: Spacing.small) {
                ForEach(LearnStage.allCases.reversed(), id: \.self) { stage in
                    HStack(spacing: Spacing.xSmall) {
                        Circle().fill(stage.chartColor).frame(width: 10, height: 10)
                        Text(stage.title)
                        Spacer(minLength: Spacing.xSmall)
                        Text("\(statistics.count(of: stage))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Bars per day for the last 7 / 30 days: correct + incorrect answers, or minutes studied.
struct ActivityChartSection: View {
    let statistics: StudyStatistics
    @Binding var range: StatisticsRange
    @Binding var metric: ActivityMetric

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack {
                Picker("statistics.range.label", selection: $range) {
                    ForEach(StatisticsRange.allCases) { Text($0.title).tag($0) }
                }
                Picker("statistics.metric.label", selection: $metric) {
                    ForEach(ActivityMetric.allCases) { Text($0.title).tag($0) }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Text(summaryText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())

            chart
                .frame(height: 200)
                .motionAwareAnimation(AppAnimation.standard, value: range)
                .motionAwareAnimation(AppAnimation.standard, value: metric)
        }
    }

    private var summaryText: String {
        let activeDayCount = statistics.dailyActivity.filter(\.isActive).count
        switch metric {
        case .answers:
            let answers = statistics.dailyActivity.map(\.answers).reduce(0, +)
            return String(localized: "statistics.activity.answersSummary \(answers) \(activeDayCount) \(range.rawValue)", bundle: .appLanguage)
        case .studyTime:
            return String(localized: "statistics.activity.timeSummary \(statistics.rangeStudySeconds.studyDurationText) \(activeDayCount) \(range.rawValue)", bundle: .appLanguage)
        }
    }

    @ViewBuilder
    private var chart: some View {
        switch metric {
        case .answers:
            Chart {
                ForEach(statistics.dailyActivity) { day in
                    BarMark(x: .value(Text("statistics.chart.day"), day.day, unit: .day), y: .value(Text("statistics.chart.correct"), day.correctAnswers))
                        .foregroundStyle(by: .value(Text("statistics.results"), String(localized: "statistics.chart.correct", bundle: .appLanguage)))
                    BarMark(x: .value(Text("statistics.chart.day"), day.day, unit: .day), y: .value(Text("statistics.chart.wrong"), day.incorrectAnswers))
                        .foregroundStyle(by: .value(Text("statistics.results"), String(localized: "statistics.chart.wrong", bundle: .appLanguage)))
                }
            }
            .chartForegroundStyleScale([
                String(localized: "statistics.chart.correct", bundle: .appLanguage): Color.green,
                String(localized: "statistics.chart.wrong", bundle: .appLanguage): Color.red.opacity(0.75),
            ])
            .chartXAxis { dayAxis }
        case .studyTime:
            Chart(statistics.dailyActivity) { day in
                BarMark(x: .value(Text("statistics.chart.day"), day.day, unit: .day), y: .value(Text("statistics.chart.minutes"), day.studySeconds / 60))
                    .foregroundStyle(Color.purple.gradient)
                    .cornerRadius(3)
            }
            .chartYAxisLabel(String(localized: "statistics.chart.minutesUnit", bundle: .appLanguage))
            .chartXAxis { dayAxis }
        }
    }

    private var dayAxis: some AxisContent {
        AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 5)) { _ in
            AxisGridLine()
            AxisValueLabel(format: range == .week ? .dateTime.weekday(.narrow) : .dateTime.day().month(.defaultDigits), centered: true)
        }
    }
}

/// Horizontal bars: how much practice happened in each study mode.
struct ModeActivityChart: View {
    let modeActivity: [StudyStatistics.ModeActivity]

    var body: some View {
        Chart(modeActivity) { item in
            BarMark(x: .value(Text("statistics.chart.count"), item.count), y: .value(Text("statistics.chart.mode"), item.mode.title))
                .foregroundStyle(item.mode.tintColor.gradient)
                .cornerRadius(4)
                .annotation(position: .trailing, alignment: .leading) {
                    Text("\(item.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
        }
        .chartXAxis(.hidden)
        .frame(height: CGFloat(modeActivity.count) * 36)
        Text("statistics.byMode.footer")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

extension LearnStage {
    /// Gray for "Not studied" so it stays visible in charts (`.secondary` is not a real color).
    var chartColor: Color {
        switch self {
        case .notStudied: Color.gray.opacity(0.35)
        case .learning: .orange
        case .mastered: .green
        }
    }
}
