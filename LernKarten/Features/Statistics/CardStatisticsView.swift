import SwiftUI

/// Everything recorded on one card: stage, accuracy, streak, views, answers per mode and dates.
struct CardStatisticsView: View {
    let card: Flashcard

    @Environment(\.dismiss) private var dismiss
    @State private var isShowingResetConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                        Text(card.term).font(.title3.bold())
                        Text(card.meaning).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, Spacing.xxSmall)
                    LabeledContent("cardStatistics.stage") {
                        Text(card.learnStage.title)
                            .fontWeight(.semibold)
                            .foregroundStyle(card.learnStage.tintColor)
                    }
                }

                Section("statistics.results") {
                    LabeledContent("statistics.accuracy", value: card.accuracy?.formatted(.percent.precision(.fractionLength(0)).locale(.appLanguage)) ?? "—")
                    LabeledContent("cardStatistics.correctAnswers", value: "\(card.correctAnswerCount)")
                    LabeledContent("cardStatistics.wrongAnswers", value: "\(card.incorrectAnswerCount)")
                    LabeledContent("cardStatistics.correctStreak", value: "\(card.correctStreak)")
                    LabeledContent("cardStatistics.flashcardViews", value: "\(card.flashcardViewCount)")
                }

                Section {
                    ForEach(StudyMode.allCases) { mode in
                        LabeledContent {
                            Text("\(card.answerCount(for: mode))").monospacedDigit()
                        } label: {
                            Label(mode.title, systemImage: mode.systemImage)
                                .foregroundStyle(.primary)
                        }
                    }
                } header: {
                    Text("cardStatistics.byMode.section")
                } footer: {
                    Text("cardStatistics.masteryFooter \(Flashcard.masteryStreak)")
                }

                Section("statistics.time") {
                    LabeledContent("cardStatistics.firstStudied", value: dateText(card.firstStudiedAt))
                    LabeledContent("cardStatistics.lastStudied", value: dateText(card.lastStudiedAt))
                    LabeledContent("cardStatistics.lastViewed", value: dateText(card.flashcardViewedAt))
                }

                Section {
                    Button("cardStatistics.reset.action", systemImage: "arrow.counterclockwise", role: .destructive) {
                        isShowingResetConfirmation = true
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("cardStatistics.title")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .confirmationDialog("cardStatistics.reset.title", isPresented: $isShowingResetConfirmation, titleVisibility: .visible) {
                Button("common.reset", role: .destructive) {
                    card.resetProgress()
                    card.flashcardViewedAt = nil
                }
            }
        }
        .macSheetFrame(minWidth: 440, minHeight: 560)
    }

    private func dateText(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(.relative(presentation: .named).locale(.appLanguage))
    }
}
