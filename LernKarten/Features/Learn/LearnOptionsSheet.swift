import SwiftUI

struct LearnOptionsSheet: View {
    @State var options: LearnOptions
    var offersStarredOnly = true
    let onApply: (LearnOptions) -> Void
    let onResetProgress: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("study.options.direction") {
                    Picker("study.options.direction", selection: $options.direction) {
                        ForEach(StudyDirection.allCases) { direction in
                            Text(direction.title).tag(direction)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section {
                    Toggle("study.questionType.multipleChoice", isOn: $options.isMultipleChoiceEnabled)
                    Toggle("study.questionType.written", isOn: $options.isWrittenEnabled)
                } header: {
                    Text("study.options.questionTypes")
                } footer: {
                    if !options.hasAnyQuestionType {
                        Text("study.options.questionTypeRequired").foregroundStyle(.red)
                    }
                }
                Section {
                    Stepper("learn.options.cardsPerRound \(options.roundSize)", value: $options.roundSize, in: LearnOptions.roundSizeRange)
                    if offersStarredOnly {
                        Toggle("study.options.starredOnly", isOn: $options.isStarredOnly)
                    }
                }
                Section {
                    Button("studySet.action.resetProgress", role: .destructive) {
                        onResetProgress()
                        dismiss()
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("learn.options.title")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.apply") {
                        onApply(options)
                        dismiss()
                    }
                    .disabled(!options.hasAnyQuestionType)
                }
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 480)
    }
}
