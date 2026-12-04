import SwiftUI

/// Shows card text as tappable words: tap a word to hear it, and while the whole text
/// is being read the current word is highlighted. Non-German notes are dimmed and skipped.
struct SpeakableWordsView: View {
    let speakableText: SpeakableText
    var font: Font = .body
    var isCentered = true

    private let speechService = SpeechService.shared

    init(text: String, language: SpeechLanguage = .german, font: Font = .body, isCentered: Bool = true) {
        speakableText = SpeakableText(text, language: language)
        self.font = font
        self.isCentered = isCentered
    }

    var body: some View {
        FlowLayout(horizontalSpacing: Spacing.xxSmall, verticalSpacing: Spacing.xxSmall, isCentered: isCentered) {
            ForEach(speakableText.words) { word in
                wordView(for: word)
            }
        }
    }

    @ViewBuilder
    private func wordView(for word: SpeakableText.Word) -> some View {
        let isHighlighted = isWordHighlighted(word)
        if word.isSpeakable, !word.spokenForm.isEmpty {
            Button {
                speechService.speak(
                    word.spokenForm,
                    language: speakableText.language,
                    highlightKey: singleWordHighlightKey(for: word)
                )
            } label: {
                Text(word.text)
                    .font(font)
                    .foregroundStyle(isHighlighted ? Color.accentColor : Color.primary)
                    .padding(.horizontal, 2)
                    .background(
                        RoundedRectangle(cornerRadius: CornerRadius.small / 2)
                            .fill(Color.accentColor.opacity(isHighlighted ? 0.18 : 0))
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .motionAwareAnimation(AppAnimation.quick, value: isHighlighted)
            .accessibilityHint("Chạm để nghe phát âm")
        } else {
            Text(word.text)
                .font(font)
                .foregroundStyle(.secondary)
        }
    }

    private func isWordHighlighted(_ word: SpeakableText.Word) -> Bool {
        guard let activeHighlightKey = speechService.activeHighlightKey else { return false }
        if activeHighlightKey == singleWordHighlightKey(for: word) { return true }
        guard
            activeHighlightKey == speakableText.speechText,
            let spokenCharacterRange = speechService.spokenCharacterRange,
            let wordRange = word.speechRange
        else { return false }
        return NSIntersectionRange(spokenCharacterRange, wordRange).length > 0
    }

    private func singleWordHighlightKey(for word: SpeakableText.Word) -> String {
        "\(speakableText.speechText)#word\(word.id)"
    }
}
