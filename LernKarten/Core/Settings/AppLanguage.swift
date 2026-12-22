import Observation
import SwiftUI

/// The language the app's interface is shown in.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case vietnamese = "vi"
    case english = "en"
    case german = "de"
    case japanese = "ja"

    /// Languages the app ships translations for, in the order used to match system preferences.
    static let supportedLanguageCodes = ["vi", "en", "de", "ja"]

    var id: String { rawValue }

    /// Language names are written in their own language, as Apple does in Settings.
    var displayName: String {
        switch self {
        case .system: String(localized: "common.systemDefault", bundle: .appLanguage)
        case .vietnamese: "Tiếng Việt"
        case .english: "English"
        case .german: "Deutsch"
        case .japanese: "日本語"
        }
    }

    /// The translation actually used: the choice itself, or for `.system` the best match
    /// for the device's preferred languages.
    var resolvedLanguageCode: String {
        guard self == .system else { return rawValue }
        return Bundle.preferredLocalizations(
            from: Self.supportedLanguageCodes,
            forPreferences: Locale.preferredLanguages
        ).first ?? "vi"
    }
}

/// Holds the interface language and applies a change immediately — no relaunch needed.
///
/// SwiftUI text follows `locale` (set on the root view); strings built in code use
/// `String(localized:bundle: .appLanguage)`, which reads from the chosen language's `.lproj`.
@MainActor
@Observable
final class LanguageController {
    static let shared = LanguageController()

    private static let appleLanguagesKey = "AppleLanguages"

    private(set) var selectedLanguage: AppLanguage
    private(set) var resolvedLanguageCode: String

    private init() {
        let storedLanguage = UserDefaults.standard.string(forKey: AppSettings.Keys.appLanguage)
            .flatMap(AppLanguage.init(rawValue:)) ?? .system
        selectedLanguage = storedLanguage
        resolvedLanguageCode = storedLanguage.resolvedLanguageCode
        LocalizationBundle.update(languageCode: resolvedLanguageCode)
    }

    /// Locale for formatting and SwiftUI string lookup.
    var locale: Locale {
        Locale(identifier: resolvedLanguageCode)
    }

    func select(_ language: AppLanguage) {
        guard language != selectedLanguage else { return }
        let defaults = UserDefaults.standard
        defaults.set(language.rawValue, forKey: AppSettings.Keys.appLanguage)
        // Also used by the system (menus, share sheets) from the next launch on.
        if language == .system {
            defaults.removeObject(forKey: Self.appleLanguagesKey)
        } else {
            defaults.set([language.rawValue], forKey: Self.appleLanguagesKey)
        }
        selectedLanguage = language
        resolvedLanguageCode = language.resolvedLanguageCode
        LocalizationBundle.update(languageCode: resolvedLanguageCode)
    }
}

/// The `.lproj` bundle of the interface language, for `String(localized:bundle:)`.
enum LocalizationBundle {
    nonisolated(unsafe) private(set) static var current: Bundle = .main
    nonisolated(unsafe) private(set) static var currentLocale: Locale = .current

    static func update(languageCode: String) {
        current = Bundle.main.path(forResource: languageCode, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        currentLocale = Locale(identifier: languageCode)
    }
}

extension Locale {
    /// Formats numbers in the interface language ("1.192" in Vietnamese, "1,192" in English).
    static var appLanguage: Locale { LocalizationBundle.currentLocale }
}

extension Bundle {
    /// Strings in the language chosen in Settings, which can differ from the launch language.
    static var appLanguage: Bundle { LocalizationBundle.current }
}

extension View {
    /// Applies the chosen interface language and rebuilds the view tree when it changes.
    func appLanguage(_ languageController: LanguageController) -> some View {
        environment(\.locale, languageController.locale)
            .id(languageController.resolvedLanguageCode)
    }
}
