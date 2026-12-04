import SwiftUI
#if canImport(AppKit)
import AppKit
#endif

/// The language the app's interface is shown in.
///
/// The choice is stored in the app's own `AppleLanguages` preference — the same setting the system's
/// per-app language option writes — so it takes effect the next time the app launches.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case vietnamese = "vi"
    case english = "en"

    private static let appleLanguagesKey = "AppleLanguages"

    var id: String { rawValue }

    /// Language names are written in their own language, as Apple does in Settings.
    var displayName: String {
        switch self {
        case .system: String(localized: "Theo hệ thống")
        case .vietnamese: "Tiếng Việt"
        case .english: "English"
        }
    }

    private var languageCode: String? {
        self == .system ? nil : rawValue
    }

    /// The language chosen in Settings (not necessarily the one on screen until the app relaunches).
    static var selected: AppLanguage {
        guard
            let chosenCodes = UserDefaults.standard.object(forKey: AppSettings.Keys.appLanguage) as? String,
            let language = AppLanguage(rawValue: chosenCodes)
        else { return .system }
        return language
    }

    static func select(_ language: AppLanguage) {
        let defaults = UserDefaults.standard
        defaults.set(language.rawValue, forKey: AppSettings.Keys.appLanguage)
        if let languageCode = language.languageCode {
            defaults.set([languageCode], forKey: appleLanguagesKey)
        } else {
            defaults.removeObject(forKey: appleLanguagesKey)
        }
    }

    #if os(macOS)
    /// Opens a fresh copy of the app and quits this one, so the new language applies immediately.
    @MainActor
    static func relaunchApp() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
    #endif
}
