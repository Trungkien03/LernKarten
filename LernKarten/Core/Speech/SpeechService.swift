import AVFoundation
import Observation

/// Reads text aloud and publishes which part is currently being spoken,
/// so views can highlight it word by word.
@MainActor
@Observable
final class SpeechService: NSObject {
    static let shared = SpeechService()

    /// Identifies what is being spoken, so only the matching view highlights it.
    private(set) var activeHighlightKey: String?
    /// UTF-16 range of the word currently being spoken inside the utterance.
    private(set) var spokenCharacterRange: NSRange?

    private let synthesizer = AVSpeechSynthesizer()
    private var activeUtterance: AVSpeechUtterance?

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Speaks only the German parts of a card text (Vietnamese notes are skipped).
    func speak(_ speakableText: SpeakableText) {
        speak(speakableText.speechText, language: speakableText.language, highlightKey: speakableText.speechText)
    }

    func speak(_ text: String, language: SpeechLanguage = .german, highlightKey: String? = nil) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        stop()

        let utterance = AVSpeechUtterance(string: trimmedText)
        utterance.voice = AVSpeechSynthesisVoice(language: language.voiceLanguageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(AppSettings.speechRate)
        activeUtterance = utterance
        activeHighlightKey = highlightKey ?? trimmedText
        spokenCharacterRange = nil
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        clearState()
    }

    private func clearState() {
        activeUtterance = nil
        activeHighlightKey = nil
        spokenCharacterRange = nil
    }

    private func handleWillSpeak(range characterRange: NSRange, of utterance: AVSpeechUtterance) {
        guard utterance === activeUtterance else { return }
        spokenCharacterRange = characterRange
    }

    private func handleDidEnd(_ utterance: AVSpeechUtterance) {
        guard utterance === activeUtterance else { return }
        clearState()
    }
}

extension SpeechService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in self.handleWillSpeak(range: characterRange, of: utterance) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.handleDidEnd(utterance) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.handleDidEnd(utterance) }
    }
}
