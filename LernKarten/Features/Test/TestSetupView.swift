import SwiftUI

struct TestSetupView: View {
    let availableCardCount: Int
    /// `nil` hides the "starred only" option (the Review list has only starred cards).
    let starredCardCount: Int?
    @Binding var configuration: TestConfiguration
    let onStart: () -> Void

    var body: some View {
        Form {
            Section {
                Stepper(value: $configuration.questionCount, in: 1...max(maximumQuestionCount, 1)) {
                    HStack {
                        Text("study.options.questionCount")
                        Spacer()
                        Text("\(min(configuration.questionCount, maximumQuestionCount)) / \(maximumQuestionCount)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                if let starredCardCount {
                    Toggle("test.setup.starredOnly \(starredCardCount)", isOn: $configuration.isStarredOnly)
                }
            } header: {
                Text("test.setup.title")
            }

            Section("test.setup.direction") {
                Picker("test.setup.direction", selection: $configuration.direction) {
                    ForEach(StudyDirection.allCases) { direction in
                        Text(direction.title).tag(direction)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section {
                ForEach(TestQuestionType.allCases) { questionType in
                    Toggle(isOn: binding(for: questionType)) {
                        Label(questionType.title, systemImage: questionType.systemImage)
                    }
                }
            } header: {
                Text("study.options.questionTypes")
            } footer: {
                if configuration.enabledQuestionTypes.isEmpty {
                    Text("study.options.questionTypeRequired").foregroundStyle(.red)
                }
            }

            Section {
                Button(action: onStart) {
                    Text("test.setup.start").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!configuration.isValid || maximumQuestionCount == 0)
                .keyboardShortcut(.defaultAction)
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .onChange(of: configuration.isStarredOnly) {
            configuration.questionCount = min(configuration.questionCount, max(maximumQuestionCount, 1))
        }
    }

    private var maximumQuestionCount: Int {
        configuration.isStarredOnly ? (starredCardCount ?? availableCardCount) : availableCardCount
    }

    private func binding(for questionType: TestQuestionType) -> Binding<Bool> {
        Binding(
            get: { configuration.enabledQuestionTypes.contains(questionType) },
            set: { isEnabled in
                if isEnabled {
                    configuration.enabledQuestionTypes.insert(questionType)
                } else {
                    configuration.enabledQuestionTypes.remove(questionType)
                }
            }
        )
    }
}
