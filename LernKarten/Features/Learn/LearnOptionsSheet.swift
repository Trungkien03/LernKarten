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
                Section("Hướng học") {
                    Picker("Hướng học", selection: $options.direction) {
                        ForEach(StudyDirection.allCases) { direction in
                            Text(direction.title).tag(direction)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section {
                    Toggle("Trắc nghiệm", isOn: $options.isMultipleChoiceEnabled)
                    Toggle("Tự luận (gõ đáp án)", isOn: $options.isWrittenEnabled)
                } header: {
                    Text("Loại câu hỏi")
                } footer: {
                    if !options.hasAnyQuestionType {
                        Text("Chọn ít nhất một loại câu hỏi.").foregroundStyle(.red)
                    }
                }
                Section {
                    Stepper("Số thẻ mỗi vòng: \(options.roundSize)", value: $options.roundSize, in: LearnOptions.roundSizeRange)
                    if offersStarredOnly {
                        Toggle("Chỉ học thẻ gắn sao", isOn: $options.isStarredOnly)
                    }
                }
                Section {
                    Button("Đặt lại tiến độ học", role: .destructive) {
                        onResetProgress()
                        dismiss()
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Tùy chọn Học")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Áp dụng") {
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
