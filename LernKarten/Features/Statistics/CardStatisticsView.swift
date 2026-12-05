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
                    LabeledContent("Trạng thái") {
                        Text(card.learnStage.title)
                            .fontWeight(.semibold)
                            .foregroundStyle(card.learnStage.tintColor)
                    }
                }

                Section("Kết quả") {
                    LabeledContent("Độ chính xác", value: card.accuracy?.formatted(.percent.precision(.fractionLength(0)).locale(.appLanguage)) ?? "—")
                    LabeledContent("Trả lời đúng", value: "\(card.correctAnswerCount)")
                    LabeledContent("Trả lời sai", value: "\(card.incorrectAnswerCount)")
                    LabeledContent("Chuỗi đúng liên tiếp", value: "\(card.correctStreak)")
                    LabeledContent("Lượt xem trong Thẻ ghi nhớ", value: "\(card.flashcardViewCount)")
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
                    Text("Theo chế độ học")
                } footer: {
                    Text("Cần \(Flashcard.masteryStreak) câu đúng liên tiếp để thẻ chuyển sang \"Đã thuộc\". Trả lời sai sẽ đưa thẻ về \"Đang học\".")
                }

                Section("Thời gian") {
                    LabeledContent("Học lần đầu", value: dateText(card.firstStudiedAt))
                    LabeledContent("Học gần nhất", value: dateText(card.lastStudiedAt))
                    LabeledContent("Xem gần nhất", value: dateText(card.flashcardViewedAt))
                }

                Section {
                    Button("Đặt lại số liệu của thẻ", systemImage: "arrow.counterclockwise", role: .destructive) {
                        isShowingResetConfirmation = true
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Thống kê thẻ")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
            .confirmationDialog("Đặt lại số liệu của thẻ này?", isPresented: $isShowingResetConfirmation, titleVisibility: .visible) {
                Button("Đặt lại", role: .destructive) {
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
