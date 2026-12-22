import SwiftUI

/// Reads text aloud. In German mode only the German parts are spoken,
/// so Vietnamese notes such as "(thường dùng số ít)" are skipped.
struct SpeakButton: View {
    let speakableText: SpeakableText

    init(text: String, language: SpeechLanguage = .german) {
        speakableText = SpeakableText(text, language: language)
    }

    var body: some View {
        Button {
            SpeechService.shared.speak(speakableText)
        } label: {
            Image(systemName: isSpeakingThisText ? "speaker.wave.3.fill" : "speaker.wave.2")
                .symbolEffect(.variableColor.iterative, isActive: isSpeakingThisText)
                .accessibilityLabel("speech.title")
        }
        .buttonStyle(.borderless)
        .disabled(speakableText.speechText.isEmpty)
        .help("speech.pronounce")
    }

    private var isSpeakingThisText: Bool {
        SpeechService.shared.activeHighlightKey == speakableText.speechText
    }
}
