import Foundation

enum SpeechLanguage: String {
    case german = "de-DE"
    case vietnamese = "vi-VN"
    case english = "en-US"

    var voiceLanguageCode: String { rawValue }
}
