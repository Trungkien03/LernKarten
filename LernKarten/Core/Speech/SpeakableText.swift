import Foundation

/// Splits card text into words, marks which ones should be read aloud
/// and builds the string sent to the speech synthesizer.
///
/// Every speakable word remembers its range inside `speechText`, so the word
/// currently being spoken can be highlighted.
struct SpeakableText: Equatable {
    struct Word: Identifiable, Equatable {
        let id: Int
        let text: String
        let isSpeakable: Bool
        /// UTF-16 range inside `speechText`; `nil` for words that are not read aloud.
        let speechRange: NSRange?

        /// The word without surrounding punctuation, used when the word is tapped on its own.
        var spokenForm: String {
            text.trimmingCharacters(in: .punctuationCharacters.union(.symbols))
        }
    }

    let language: SpeechLanguage
    let words: [Word]
    let speechText: String

    init(_ text: String, language: SpeechLanguage) {
        self.language = language

        var words: [Word] = []
        var speechText = ""
        for segment in Self.segments(of: text) {
            let isSegmentSpeakable = language != .german || !segment.isBracketed || LanguageDetector.isGerman(segment.text)
            for wordText in segment.text.split(whereSeparator: \.isWhitespace).map(String.init) {
                var speechRange: NSRange?
                if isSegmentSpeakable {
                    if !speechText.isEmpty { speechText += " " }
                    speechRange = NSRange(location: speechText.utf16.count, length: wordText.utf16.count)
                    speechText += wordText
                }
                words.append(Word(id: words.count, text: wordText, isSpeakable: isSegmentSpeakable, speechRange: speechRange))
            }
        }
        self.words = words
        self.speechText = speechText
    }

    // MARK: - Segmentation

    private struct Segment {
        let text: String
        let isBracketed: Bool
    }

    /// `"der Streit (thường dùng số ít)"` → `["der Streit ", "(thường dùng số ít)"]`.
    private static func segments(of text: String) -> [Segment] {
        var segments: [Segment] = []
        var currentText = ""
        var bracketDepth = 0

        func closeCurrentSegment(isBracketed: Bool) {
            if !currentText.isEmpty {
                segments.append(Segment(text: currentText, isBracketed: isBracketed))
            }
            currentText = ""
        }

        for character in text {
            switch character {
            case "(", "[":
                if bracketDepth == 0 { closeCurrentSegment(isBracketed: false) }
                bracketDepth += 1
                currentText.append(character)
            case ")", "]":
                currentText.append(character)
                bracketDepth = max(0, bracketDepth - 1)
                if bracketDepth == 0 { closeCurrentSegment(isBracketed: true) }
            default:
                currentText.append(character)
            }
        }
        closeCurrentSegment(isBracketed: bracketDepth > 0)
        return segments
    }
}
