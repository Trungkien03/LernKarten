import Foundation

enum SpeechLanguage: String {
    case german = "de-DE"
    case vietnamese = "vi-VN"

    var voiceLanguageCode: String { rawValue }
}
