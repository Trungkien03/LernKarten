import SwiftUI

/// User preferences stored in `UserDefaults` and read through `@AppStorage`.
enum AppSettings {
    enum Keys {
        static let appearance = "settings.appearance"
        static let appLanguage = "settings.appLanguage"
        static let isHapticsEnabled = "settings.isHapticsEnabled"
        static let defaultStudyDirection = "settings.defaultStudyDirection"
        static let learnRoundSize = "settings.learnRoundSize"
        static let flashcardFrontSide = "settings.flashcardFrontSide"
        static let isFlashcardAutoSpeakEnabled = "settings.isFlashcardAutoSpeakEnabled"
        static let isCorrectAnswerSpeechEnabled = "settings.isCorrectAnswerSpeechEnabled"
        static let isShuffleByDefaultEnabled = "settings.isShuffleByDefaultEnabled"
        static let speechRate = "settings.speechRate"
        /// Which library the sidebar shows: flashcards or pages.
        static let sidebarSection = "settings.sidebarSection"
    }

    enum Defaults {
        static let appearance = AppearanceMode.system
        static let isHapticsEnabled = true
        static let defaultStudyDirection = StudyDirection.definitionToTerm
        static let learnRoundSize = 7
        static let flashcardFrontSide = FlashcardFrontSide.term
        static let isFlashcardAutoSpeakEnabled = false
        static let isCorrectAnswerSpeechEnabled = true
        static let isShuffleByDefaultEnabled = false
        /// Multiplier of the system default speaking rate.
        static let speechRate = 0.9
        static let speechRateRange = 0.5...1.2
    }

    // MARK: - Non-view access (sessions, services)

    static var defaultStudyDirection: StudyDirection {
        UserDefaults.standard.string(forKey: Keys.defaultStudyDirection)
            .flatMap(StudyDirection.init(rawValue:)) ?? Defaults.defaultStudyDirection
    }

    static var learnRoundSize: Int {
        let storedValue = UserDefaults.standard.integer(forKey: Keys.learnRoundSize)
        return LearnOptions.roundSizeRange.contains(storedValue) ? storedValue : Defaults.learnRoundSize
    }

    static var flashcardFrontSide: FlashcardFrontSide {
        UserDefaults.standard.string(forKey: Keys.flashcardFrontSide)
            .flatMap(FlashcardFrontSide.init(rawValue:)) ?? Defaults.flashcardFrontSide
    }

    static var isFlashcardAutoSpeakEnabled: Bool {
        UserDefaults.standard.object(forKey: Keys.isFlashcardAutoSpeakEnabled) as? Bool ?? Defaults.isFlashcardAutoSpeakEnabled
    }

    /// Learn, Write and Match read the term aloud after a correct answer.
    static var isCorrectAnswerSpeechEnabled: Bool {
        UserDefaults.standard.object(forKey: Keys.isCorrectAnswerSpeechEnabled) as? Bool ?? Defaults.isCorrectAnswerSpeechEnabled
    }

    static var isShuffleByDefaultEnabled: Bool {
        UserDefaults.standard.object(forKey: Keys.isShuffleByDefaultEnabled) as? Bool ?? Defaults.isShuffleByDefaultEnabled
    }

    static var speechRate: Double {
        let storedValue = UserDefaults.standard.object(forKey: Keys.speechRate) as? Double ?? Defaults.speechRate
        return min(max(storedValue, Defaults.speechRateRange.lowerBound), Defaults.speechRateRange.upperBound)
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: String(localized: "common.systemDefault", bundle: .appLanguage)
        case .light: String(localized: "settings.appearance.light", bundle: .appLanguage)
        case .dark: String(localized: "settings.appearance.dark", bundle: .appLanguage)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
