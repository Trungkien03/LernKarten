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
    @AppStorage(AppSettings.Keys.isCorrectAnswerSpeechEnabled) private var isCorrectAnswerSpeechEnabled = AppSettings.Defaults.isCorrectAnswerSpeechEnabled
    @AppStorage(AppSettings.Keys.isShuffleByDefaultEnabled) private var isShuffleByDefaultEnabled = AppSettings.Defaults.isShuffleByDefaultEnabled
    @AppStorage(AppSettings.Keys.speechRate) private var speechRate = AppSettings.Defaults.speechRate

    @State private var isShowingResetProgressConfirmation = false
    @State private var dataActionMessage: String?
    @State private var hapticPreviewTrigger = HapticTrigger()
    @State private var iCloudStatus: ICloudSyncStatus = .checking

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
            .navigationTitle("settings.title")
            .inlineNavigationTitleDisplay()
            .toolbar {
                if showsDoneButton {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("common.done") { dismiss() }
                    }
                }
            }
            .confirmationDialog(
                String(localized: "settings.resetProgress.title", bundle: .appLanguage),
                isPresented: $isShowingResetProgressConfirmation,
                titleVisibility: .visible
            ) {
                Button("settings.resetProgress.confirm", role: .destructive, action: resetAllProgress)
            } message: {
                Text("settings.resetProgress.message")
            }
            .alert("common.finished", isPresented: isShowingDataActionMessage) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(dataActionMessage ?? "")
            }
            .hapticFeedback(hapticPreviewTrigger)
            .task { iCloudStatus = await ICloudSyncStatus.current() }
            #if DEBUG
            .navigationDestination(isPresented: .constant(ScreenshotDemoData.isShowing(.storage))) {
                StorageManagementView()
            }
            #endif
        }
        .macSheetFrame(minWidth: 480, minHeight: 560)
    }

    // MARK: - Sections

    private var languageSection: some View {
        Section {
            Picker("settings.language.app", selection: languageSelection) {
                ForEach(AppLanguage.allCases) { language in
                    Text(verbatim: language.displayName).tag(language)
                }
            }
        } header: {
            Text("settings.language.section")
        } footer: {
            Text("settings.language.footer")
        }
    }

    private var languageSelection: Binding<AppLanguage> {
        Binding(
            get: { LanguageController.shared.selectedLanguage },
            set: { newLanguage in
                hapticPreviewTrigger.fire(.selection)
                withMotionAwareAnimation { LanguageController.shared.select(newLanguage) }
            }
        )
    }

    private var appearanceSection: some View {
        Section("settings.appearance.section") {
            Picker("settings.appearance.mode", selection: $appearance) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
        }
    }

    private var syncSection: some View {
        Section {
            LabeledContent("settings.sync.iCloud") {
                Label(iCloudStatus.title, systemImage: iCloudStatus.systemImage)
                    .foregroundStyle(iCloudStatus.tintColor)
                    .lineLimit(1)
            }
        } header: {
            Text("settings.sync.section")
        } footer: {
            Text(iCloudStatus == .signedOut
                 ? String(localized: "settings.sync.footer.signedOut", bundle: .appLanguage)
                 : String(localized: "settings.sync.footer.available", bundle: .appLanguage))
        }
    }

    private var studySection: some View {
        Section {
            Picker("settings.study.answerWith", selection: $defaultStudyDirection) {
                ForEach(StudyDirection.allCases) { direction in
                    Text(direction.answerSideTitle).tag(direction)
                }
            }
            Picker("settings.study.flashcardFrontSide", selection: $flashcardFrontSide) {
                ForEach(FlashcardFrontSide.allCases) { side in
                    Text(side.title).tag(side)
                }
            }
            Stepper(value: $learnRoundSize, in: LearnOptions.roundSizeRange) {
                LabeledContent("settings.study.cardsPerRound", value: "\(learnRoundSize)")
            }
            Toggle("settings.study.shuffleByDefault", isOn: $isShuffleByDefaultEnabled)
            NavigationLink {
                StudyModeSettingsView()
            } label: {
                Label("settings.study.modeOptions", systemImage: "slider.horizontal.3")
            }
        } header: {
            Text("study.menu.title")
        } footer: {
            Text("settings.study.footer")
        }
    }

    private var speechSection: some View {
        Section {
            Toggle("settings.speech.autoRead", isOn: $isFlashcardAutoSpeakEnabled)
            Toggle("settings.speech.readCorrectAnswer", isOn: $isCorrectAnswerSpeechEnabled)
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                LabeledContent("settings.speech.rate", value: speechRate.formatted(.percent.precision(.fractionLength(0))))
                Slider(value: $speechRate, in: AppSettings.Defaults.speechRateRange) {
                    Text("settings.speech.rate")
                } minimumValueLabel: {
                    Image(systemName: "tortoise")
                } maximumValueLabel: {
                    Image(systemName: "hare")
                }
            }
            Button("settings.speech.preview", systemImage: "speaker.wave.2") {
                SpeechService.shared.speak("Guten Morgen! Wie geht es dir?")
            }
        } header: {
            Text("speech.title")
        } footer: {
            Text("settings.speech.footer")
        }
    }

    private var feedbackSection: some View {
        Section {
            Toggle("settings.feedback.haptics", isOn: $isHapticsEnabled)
                .onChange(of: isHapticsEnabled) { _, isEnabled in
                    if isEnabled { hapticPreviewTrigger.fire(.success) }
                }
        } header: {
            Text("settings.feedback.section")
        } footer: {
            Text("settings.feedback.footer")
        }
    }

    private var dataSection: some View {
        Section("common.data") {
            NavigationLink {
                StorageManagementView()
            } label: {
                Label("storage.title", systemImage: "internaldrive")
            }
            NavigationLink {
                LibraryBackupView()
            } label: {
                Label("backup.title", systemImage: "externaldrive.badge.timemachine")
            }
            Button("settings.resetProgress.action", systemImage: "arrow.counterclockwise", role: .destructive) {
                isShowingResetProgressConfirmation = true
            }
        }
    }

    private var aboutSection: some View {
        Section("settings.about.section") {
            LabeledContent("settings.about.version", value: Self.appVersion)
            LabeledContent("settings.about.importExportFormat", value: String(localized: "settings.about.quizletCompatible", bundle: .appLanguage))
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
        StudyResumeStore.clearAll()
        UserDefaults.standard.removeObject(forKey: StudySource.reviewBestMatchKey)
        dataActionMessage = String(localized: "settings.resetProgress.finished \(allStudySets.count)", bundle: .appLanguage)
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
