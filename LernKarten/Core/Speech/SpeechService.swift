import AVFoundation
import Observation
import OSLog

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

    private static let logger = Logger(subsystem: "com.trungkien.LernKarten", category: "Speech")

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
        activateAudioSession()

        let utterance = AVSpeechUtterance(string: trimmedText)
        // Falls back to the system voice when the language's voice isn't installed, so it is never silent.
        utterance.voice = AVSpeechSynthesisVoice(language: language.voiceLanguageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(AppSettings.speechRate)
        activeUtterance = utterance
        activeHighlightKey = highlightKey ?? trimmedText
        spokenCharacterRange = nil
        synthesizer.speak(utterance)
    }

    /// Reads the term after a correct answer in Learn, Write and Match (not Test), if enabled in Settings.
    func speakCorrectAnswer(term: String) {
        guard AppSettings.isCorrectAnswerSpeechEnabled else { return }
        speak(SpeakableText(term, language: .german))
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

    // MARK: - Audio session (iOS / iPadOS)

    /// Without an explicit session iOS uses `.soloAmbient`, which is muted by the Ring/Silent switch —
    /// pronunciation would be silent on many iPhones even at full volume. `.playback` + `.spokenAudio`
    /// is what reading and language apps use: audible in silent mode, and other audio is lowered meanwhile.
    private func activateAudioSession() {
        #if os(iOS)
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try audioSession.setActive(true)
        } catch {
            Self.logger.error("Could not activate audio session: \(error.localizedDescription)")
        }
        #endif
    }

    /// Gives the volume back to music or podcasts that were lowered while speaking.
    private func deactivateAudioSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func handleWillSpeak(range characterRange: NSRange, of utterance: AVSpeechUtterance) {
        guard utterance === activeUtterance else { return }
        spokenCharacterRange = characterRange
    }

    private func handleDidEnd(_ utterance: AVSpeechUtterance) {
        guard utterance === activeUtterance else { return }
        clearState()
        if !synthesizer.isSpeaking { deactivateAudioSession() }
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
