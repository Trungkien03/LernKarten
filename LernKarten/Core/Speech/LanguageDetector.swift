import Foundation
import NaturalLanguage

/// Tells German fragments apart from Vietnamese notes inside a card,
/// e.g. in `"der Streit (thường dùng số ít)"` only `"der Streit"` is German.
enum LanguageDetector {
    private static let vietnameseOnlyCharacters = CharacterSet(
        charactersIn: "ăâêôơưđạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịĩìíọỏốồổỗộớờởỡợụủũứừửữựỳỵỷỹýàáãèéòóõùú"
            + "ĂÂÊÔƠƯĐẠẢẤẦẨẪẬẮẰẲẴẶẸẺẼẾỀỂỄỆỈỊĨÌÍỌỎỐỒỔỖỘỚỜỞỠỢỤỦŨỨỪỬỮỰỲỴỶỸÝÀÁÃÈÉÒÓÕÙÚ"
    )

    static func isGerman(_ fragment: String) -> Bool {
        let trimmedFragment = fragment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedFragment.isEmpty else { return false }

        // Vietnamese tone marks never appear in German, so they are a reliable signal.
        if trimmedFragment.unicodeScalars.contains(where: vietnameseOnlyCharacters.contains) {
            return false
        }

        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.german, .vietnamese, .english]
        recognizer.processString(trimmedFragment)
        let vietnameseProbability = recognizer.languageHypotheses(withMaximum: 3)[.vietnamese] ?? 0
        return vietnameseProbability < 0.5
    }

    /// Picks the voice for a definition: Vietnamese if it has Vietnamese letters,
    /// otherwise English or German by language recognition.
    static func definitionSpeechLanguage(of text: String) -> SpeechLanguage {
        if text.unicodeScalars.contains(where: vietnameseOnlyCharacters.contains) {
            return .vietnamese
        }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.english, .german, .vietnamese]
        recognizer.processString(text)
        switch recognizer.dominantLanguage {
        case .german: return .german
        case .vietnamese: return .vietnamese
        default: return .english
        }
    }
}
