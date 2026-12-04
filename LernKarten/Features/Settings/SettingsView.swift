import SwiftData
import SwiftUI

/// App preferences. Shown as a sheet on iOS / iPadOS and as the Settings window (⌘,) on macOS.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @AppStorage(AppSettings.Keys.appearance) private var appearance = AppSettings.Defaults.appearance
    @AppStorage(AppSettings.Keys.isHapticsEnabled) private var isHapticsEnabled = AppSettings.Defaults.isHapticsEnabled
    @AppStorage(AppSettings.Keys.defaultStudyDirection) private var defaultStudyDirection = AppSettings.Defaults.defaultStudyDirection
    @AppStorage(AppSettings.Keys.learnRoundSize) private var learnRoundSize = AppSettings.Defaults.learnRoundSize
    @AppStorage(AppSettings.Keys.flashcardFrontSide) private var flashcardFrontSide = AppSettings.Defaults.flashcardFrontSide
    @AppStorage(AppSettings.Keys.isFlashcardAutoSpeakEnabled) private var isFlashcardAutoSpeakEnabled = AppSettings.Defaults.isFlashcardAutoSpeakEnabled
    @AppStorage(AppSettings.Keys.isShuffleByDefaultEnabled) private var isShuffleByDefaultEnabled = AppSettings.Defaults.isShuffleByDefaultEnabled
    @AppStorage(AppSettings.Keys.speechRate) private var speechRate = AppSettings.Defaults.speechRate

    @State private var isShowingResetProgressConfirmation = false
    @State private var dataActionMessage: String?
    @State private var hapticPreviewTrigger = HapticTrigger()
    @State private var iCloudStatus: ICloudSyncStatus = .checking
    @State private var selectedLanguage = AppLanguage.selected
    /// The interface keeps its current language until the app relaunches.
    @State private var needsRelaunchForLanguage = false

    /// `true` when shown in a sheet (iOS) and needs its own Done button.
    var showsDoneButton = true

    var body: some View {
        NavigationStack {
            Form {
                languageSection
                appearanceSection
                syncSection
                studySection
                speechSection
                feedbackSection
                dataSection
                aboutSection
            }
            .formStyle(.grouped)
            .navigationTitle("Cài đặt")
            .inlineNavigationTitleDisplay()
            .toolbar {
                if showsDoneButton {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Xong") { dismiss() }
                    }
                }
            }
            .confirmationDialog(
                String(localized: "Đặt lại tiến độ của tất cả học phần?"),
                isPresented: $isShowingResetProgressConfirmation,
                titleVisibility: .visible
            ) {
                Button("Đặt lại tất cả", role: .destructive, action: resetAllProgress)
            } message: {
                Text("Mọi thẻ sẽ trở về \"Chưa học\" và kỷ lục Ghép thẻ bị xóa. Không thể hoàn tác.")
            }
            .alert("Hoàn tất", isPresented: isShowingDataActionMessage) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(dataActionMessage ?? "")
            }
            .hapticFeedback(hapticPreviewTrigger)
            .task { iCloudStatus = await ICloudSyncStatus.current() }
        }
        .macSheetFrame(minWidth: 480, minHeight: 560)
    }

    // MARK: - Sections

    private var languageSection: some View {
        Section {
            Picker("Ngôn ngữ ứng dụng", selection: $selectedLanguage) {
                ForEach(AppLanguage.allCases) { language in
                    Text(verbatim: language.displayName).tag(language)
                }
            }
            .onChange(of: selectedLanguage) { _, newLanguage in
                AppLanguage.select(newLanguage)
                withMotionAwareAnimation { needsRelaunchForLanguage = true }
                hapticPreviewTrigger.fire(.selection)
            }
            #if os(macOS)
            if needsRelaunchForLanguage {
                Button("Khởi động lại ngay", systemImage: "arrow.clockwise") {
                    AppLanguage.relaunchApp()
                }
            }
            #endif
        } header: {
            Text("Ngôn ngữ")
        } footer: {
            if needsRelaunchForLanguage {
                #if os(macOS)
                Text("Ngôn ngữ mới sẽ được áp dụng sau khi khởi động lại ứng dụng.")
                #else
                Text("Đóng hẳn ứng dụng (vuốt lên trong trình chuyển ứng dụng) rồi mở lại để áp dụng ngôn ngữ mới.")
                #endif
            } else {
                Text("Nội dung thẻ học không bị dịch, chỉ giao diện thay đổi.")
            }
        }
    }

    private var appearanceSection: some View {
        Section("Giao diện") {
            Picker("Chế độ hiển thị", selection: $appearance) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
        }
    }

    private var syncSection: some View {
        Section {
            LabeledContent("Đồng bộ iCloud") {
                Label(iCloudStatus.title, systemImage: iCloudStatus.systemImage)
                    .foregroundStyle(iCloudStatus.tintColor)
                    .lineLimit(1)
            }
        } header: {
            Text("Đồng bộ")
        } footer: {
            Text(iCloudStatus == .signedOut
                 ? String(localized: "Đăng nhập cùng một Apple ID và bật iCloud trên iPhone, iPad và Mac để đồng bộ học phần và tiến độ học.")
                 : String(localized: "Học phần, tiến độ từng thẻ, thẻ gắn sao và kỷ lục Ghép thẻ tự đồng bộ giữa các thiết bị dùng chung Apple ID. Cài đặt trong màn hình này được lưu riêng trên từng thiết bị."))
        }
    }

    private var studySection: some View {
        Section {
            Picker("Trả lời bằng", selection: $defaultStudyDirection) {
                ForEach(StudyDirection.allCases) { direction in
                    Text(direction.answerSideTitle).tag(direction)
                }
            }
            Picker("Mặt trước thẻ ghi nhớ", selection: $flashcardFrontSide) {
                ForEach(FlashcardFrontSide.allCases) { side in
                    Text(side.title).tag(side)
                }
            }
            Stepper(value: $learnRoundSize, in: LearnOptions.roundSizeRange) {
                LabeledContent("Số thẻ mỗi vòng Học", value: "\(learnRoundSize)")
            }
            Toggle("Trộn thẻ mặc định", isOn: $isShuffleByDefaultEnabled)
        } header: {
            Text("Học tập")
        } footer: {
            Text("Áp dụng khi bắt đầu một phiên học mới.")
        }
    }

    private var speechSection: some View {
        Section("Phát âm") {
            Toggle("Tự động đọc thuật ngữ khi lật thẻ", isOn: $isFlashcardAutoSpeakEnabled)
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                LabeledContent("Tốc độ đọc", value: speechRate.formatted(.percent.precision(.fractionLength(0))))
                Slider(value: $speechRate, in: AppSettings.Defaults.speechRateRange) {
                    Text("Tốc độ đọc")
                } minimumValueLabel: {
                    Image(systemName: "tortoise")
                } maximumValueLabel: {
                    Image(systemName: "hare")
                }
            }
            Button("Nghe thử", systemImage: "speaker.wave.2") {
                SpeechService.shared.speak("Guten Morgen! Wie geht es dir?")
            }
        }
    }

    private var feedbackSection: some View {
        Section {
            Toggle("Rung phản hồi (Haptics)", isOn: $isHapticsEnabled)
                .onChange(of: isHapticsEnabled) { _, isEnabled in
                    if isEnabled { hapticPreviewTrigger.fire(.success) }
                }
        } header: {
            Text("Phản hồi")
        } footer: {
            Text("Rung nhẹ khi trả lời đúng/sai, lật thẻ, ghép cặp và hoàn thành phiên học. Trên Mac cần trackpad Force Touch.")
        }
    }

    private var dataSection: some View {
        Section("Dữ liệu") {
            Button("Thêm lại bộ từ vựng mẫu", systemImage: "tray.and.arrow.down") {
                let sampleSet = SampleDataSeeder.insertSampleSet(into: modelContext)
                dataActionMessage = sampleSet.map { String(localized: "Đã thêm \"\($0.title)\" với \($0.cardList.count) thẻ.") }
                    ?? String(localized: "Không tìm thấy dữ liệu mẫu.")
            }
            Button("Đặt lại tiến độ tất cả học phần", systemImage: "arrow.counterclockwise", role: .destructive) {
                isShowingResetProgressConfirmation = true
            }
        }
    }

    private var aboutSection: some View {
        Section("Thông tin") {
            LabeledContent("Phiên bản", value: Self.appVersion)
            LabeledContent("Định dạng nhập/xuất", value: String(localized: "Tương thích Quizlet"))
        }
    }

    // MARK: - Actions

    private var isShowingDataActionMessage: Binding<Bool> {
        Binding(
            get: { dataActionMessage != nil },
            set: { isPresented in
                if !isPresented { dataActionMessage = nil }
            }
        )
    }

    private func resetAllProgress() {
        let allStudySets = (try? modelContext.fetch(FetchDescriptor<StudySet>())) ?? []
        for studySet in allStudySets {
            studySet.resetLearningProgress()
            studySet.bestMatchDuration = nil
        }
        dataActionMessage = String(localized: "Đã đặt lại tiến độ của \(allStudySets.count) học phần.")
    }

    private static var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
        .modelContainer(ModelContainerFactory.preview)
}
