import SwiftUI

/// A card that flips in 3D between its front and back faces.
struct FlippableCardView: View {
    @Bindable var card: Flashcard
    let frontSide: FlashcardFrontSide
    let isShowingBack: Bool
    /// Grows text and padding with the card, 1 = phone-sized card.
    var contentScale: CGFloat = 1

    /// Base sizes follow Dynamic Type; `contentScale` enlarges them on big cards.
    @ScaledMetric(relativeTo: .largeTitle) private var baseTermFontSize: CGFloat = 34
    @ScaledMetric(relativeTo: .title) private var baseMeaningFontSize: CGFloat = 28
    @ScaledMetric(relativeTo: .callout) private var baseExampleFontSize: CGFloat = 16

    @Environment(\.accessibilityReduceMotion) private var isReduceMotionEnabled
    @State private var starToggleCount = 0

    var body: some View {
        ZStack {
            cardFace(showsTerm: frontSide == .term)
                .opacity(isShowingBack ? 0 : 1)
                .accessibilityHidden(isShowingBack)
            cardFace(showsTerm: frontSide != .term)
                .rotation3DEffect(.degrees(isReduceMotionEnabled ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(isShowingBack ? 1 : 0)
                .accessibilityHidden(!isShowingBack)
        }
        // Under Reduce Motion the faces cross-fade instead of rotating.
        .rotation3DEffect(
            .degrees(isShowingBack && !isReduceMotionEnabled ? 180 : 0),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.4
        )
        .animation(isReduceMotionEnabled ? .easeInOut(duration: 0.2) : AppAnimation.flip, value: isShowingBack)
    }

    private func cardFace(showsTerm: Bool) -> some View {
        VStack(spacing: Spacing.medium) {
            HStack(spacing: Spacing.small) {
                Text(showsTerm ? String(localized: "card.term", bundle: .appLanguage) : String(localized: "card.definition", bundle: .appLanguage))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: Spacing.xSmall)
                if showsTerm {
                    SpeakButton(text: card.term)
                }
                starButton
            }

            ViewThatFits(in: .vertical) {
                faceContent(showsTerm: showsTerm)
                    .frame(maxHeight: .infinity)
                ScrollView {
                    faceContent(showsTerm: showsTerm)
                        .padding(.vertical, Spacing.xSmall)
                }
            }

            Text(Self.interactionHint)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(contentScale > 1.3 ? Spacing.xxLarge : Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: CornerRadius.xLarge)
                .fill(Color.cardBackground)
                .shadow(color: .black.opacity(0.08), radius: 16, y: 8)
        )
    }

    @ViewBuilder
    private func faceContent(showsTerm: Bool) -> some View {
        if showsTerm {
            SpeakableWordsView(text: card.term, font: .system(size: baseTermFontSize * contentScale, weight: .semibold))
        } else {
            VStack(spacing: Spacing.medium * contentScale) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xSmall) {
                    Text(card.meaning)
                        .font(.system(size: baseMeaningFontSize * contentScale, weight: .medium))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    SpeakButton(text: card.meaning, language: LanguageDetector.definitionSpeechLanguage(of: card.meaning))
                }
                if let exampleSentence = card.exampleSentence {
                    VStack(spacing: Spacing.xSmall) {
                        HStack(spacing: Spacing.xxSmall) {
                            Text("card.example")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            SpeakButton(text: exampleSentence)
                        }
                        SpeakableWordsView(
                            text: exampleSentence,
                            font: .system(size: baseExampleFontSize * max(1, contentScale * 0.85)).italic()
                        )
                    }
                }
            }
        }
    }

    private static var interactionHint: String {
        #if os(macOS)
        String(localized: "flashcards.hint.keyboard", bundle: .appLanguage)
        #else
        String(localized: "flashcards.hint.touch", bundle: .appLanguage)
        #endif
    }

    private var starButton: some View {
        Button {
            card.isStarred.toggle()
            starToggleCount += 1
        } label: {
            Image(systemName: card.isStarred ? "star.fill" : "star")
                .foregroundStyle(card.isStarred ? .yellow : .secondary)
                .symbolEffect(.bounce, value: starToggleCount)
                .frame(minWidth: HitTarget.minimum / 1.5, minHeight: HitTarget.minimum / 1.5)
                .contentShape(Rectangle())
                .accessibilityLabel(card.isStarred ? String(localized: "card.action.removeFromReview", bundle: .appLanguage) : String(localized: "card.action.addToReview", bundle: .appLanguage))
        }
        .buttonStyle(.borderless)
        .hapticFeedback(.selection, trigger: starToggleCount)
    }
}
