import SwiftUI

/// Default options for each study mode. A new session starts from these values;
/// changing options inside a session only affects that session.
struct StudyModeSettingsView: View {
    private typealias Keys = StudyModeSettings.Keys
    private typealias Defaults = StudyModeSettings.Defaults

    // An empty direction means "follow the general Answer with setting".
    @AppStorage(Keys.learnDirection) private var learnDirection = ""
    @AppStorage(Keys.learnMultipleChoice) private var isLearnMultipleChoiceEnabled = true
    @AppStorage(Keys.learnWritten) private var isLearnWrittenEnabled = true
    @AppStorage(AppSettings.Keys.learnRoundSize) private var learnRoundSize = AppSettings.Defaults.learnRoundSize

    @AppStorage(Keys.writeDirection) private var writeDirection = ""
    @AppStorage(Keys.writeShuffle) private var isWriteShuffled = AppSettings.isShuffleByDefaultEnabled
    @AppStorage(Keys.writeAcceptsAlmostCorrect) private var writeAcceptsAlmostCorrect = false

    @AppStorage(Keys.matchPairCount) private var matchPairCount = Defaults.matchPairCount
    @AppStorage(Keys.matchHasPenalty) private var matchHasPenalty = true

    @AppStorage(Keys.testDirection) private var testDirection = ""
    @AppStorage(Keys.testQuestionCount) private var testQuestionCount = Defaults.testQuestionCount
    @State private var testQuestionTypes = StudyModeSettings.testQuestionTypes

    @State private var isShowingResetConfirmation = false

    var body: some View {
        Form {
            learnSection
            writeSection
            matchSection
            testSection
            Section {
                Button("Khôi phục mặc định", systemImage: "arrow.counterclockwise", role: .destructive) {
                    isShowingResetConfirmation = true
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Tùy chọn chế độ học")
        .inlineNavigationTitleDisplay()
        .confirmationDialog("Khôi phục tùy chọn mặc định?", isPresented: $isShowingResetConfirmation, titleVisibility: .visible) {
            Button("Khôi phục", role: .destructive, action: resetAll)
        }
    }

    // MARK: - Sections

    private var learnSection: some View {
        Section {
            directionPicker(selection: $learnDirection)
            Toggle("Trắc nghiệm", isOn: $isLearnMultipleChoiceEnabled)
                .disabled(isLearnMultipleChoiceEnabled && !isLearnWrittenEnabled)
            Toggle("Tự luận (gõ đáp án)", isOn: $isLearnWrittenEnabled)
                .disabled(isLearnWrittenEnabled && !isLearnMultipleChoiceEnabled)
            Stepper(value: $learnRoundSize, in: LearnOptions.roundSizeRange) {
                LabeledContent("Số thẻ mỗi vòng", value: "\(learnRoundSize)")
            }
        } header: {
            modeHeader(.learn)
        }
    }

    private var writeSection: some View {
        Section {
            directionPicker(selection: $writeDirection)
            Toggle("Trộn thẻ", isOn: $isWriteShuffled)
            Toggle("Chấp nhận lỗi gõ nhỏ", isOn: $writeAcceptsAlmostCorrect)
        } header: {
            modeHeader(.write)
        } footer: {
            Text("Khi bật, đáp án sai một chữ cái được tính là đúng ngay, không cần bấm \"Tôi đã đúng\".")
        }
    }

    private var matchSection: some View {
        Section {
            Stepper(value: $matchPairCount, in: Defaults.matchPairCountRange) {
                LabeledContent("Số cặp mỗi ván", value: "\(matchPairCount)")
            }
            Toggle("Cộng 1 giây khi ghép sai", isOn: $matchHasPenalty)
        } header: {
            modeHeader(.match)
        } footer: {
            Text("Mỗi ván lấy thẻ chưa ghép trước, nên sau vài ván bạn sẽ đi hết cả bộ thẻ.")
        }
    }

    private var testSection: some View {
        Section {
            directionPicker(selection: $testDirection)
            Stepper(value: $testQuestionCount, in: Defaults.testQuestionCountRange, step: 5) {
                LabeledContent("Số câu hỏi", value: "\(testQuestionCount)")
            }
            ForEach(TestQuestionType.allCases) { questionType in
                Toggle(isOn: binding(for: questionType)) {
                    Label(questionType.title, systemImage: questionType.systemImage)
                }
                .disabled(testQuestionTypes == [questionType])
            }
        } header: {
            modeHeader(.test)
        } footer: {
            Text("Bạn vẫn có thể đổi các tùy chọn này trước khi bắt đầu từng bài kiểm tra.")
        }
    }

    // MARK: - Helpers

    private func modeHeader(_ mode: StudyMode) -> some View {
        Label(mode.title, systemImage: mode.systemImage)
    }

    private func directionPicker(selection: Binding<String>) -> some View {
        Picker("Trả lời bằng", selection: selection) {
            Text("Theo cài đặt chung").tag("")
            ForEach(StudyDirection.allCases) { direction in
                Text(direction.answerSideTitle).tag(direction.rawValue)
            }
        }
    }

    private func binding(for questionType: TestQuestionType) -> Binding<Bool> {
        Binding(
            get: { testQuestionTypes.contains(questionType) },
            set: { isEnabled in
                if isEnabled {
                    testQuestionTypes.insert(questionType)
                } else if testQuestionTypes.count > 1 {
                    testQuestionTypes.remove(questionType)
                }
                StudyModeSettings.setTestQuestionTypes(testQuestionTypes)
            }
        )
    }

    private func resetAll() {
        StudyModeSettings.resetAll()
        UserDefaults.standard.removeObject(forKey: AppSettings.Keys.learnRoundSize)
        learnDirection = ""
        isLearnMultipleChoiceEnabled = true
        isLearnWrittenEnabled = true
        learnRoundSize = AppSettings.Defaults.learnRoundSize
        writeDirection = ""
        isWriteShuffled = AppSettings.isShuffleByDefaultEnabled
        writeAcceptsAlmostCorrect = false
        matchPairCount = Defaults.matchPairCount
        matchHasPenalty = true
        testDirection = ""
        testQuestionCount = Defaults.testQuestionCount
        testQuestionTypes = Defaults.testQuestionTypes
        StudyModeSettings.resetAll()
        UserDefaults.standard.removeObject(forKey: AppSettings.Keys.learnRoundSize)
    }
}

#Preview {
    NavigationStack { StudyModeSettingsView() }
}
