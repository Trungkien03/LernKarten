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
                        Text("Số câu hỏi")
                        Spacer()
                        Text("\(min(configuration.questionCount, maximumQuestionCount)) / \(maximumQuestionCount)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                if let starredCardCount {
                    Toggle("Chỉ dùng thẻ gắn sao (\(starredCardCount))", isOn: $configuration.isStarredOnly)
                }
            } header: {
                Text("Cài đặt bài kiểm tra")
            }

            Section("Hướng trả lời") {
                Picker("Hướng trả lời", selection: $configuration.direction) {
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
                Text("Loại câu hỏi")
            } footer: {
                if configuration.enabledQuestionTypes.isEmpty {
                    Text("Chọn ít nhất một loại câu hỏi.").foregroundStyle(.red)
                }
            }

            Section {
                Button(action: onStart) {
                    Text("Bắt đầu kiểm tra").frame(maxWidth: .infinity)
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
