import SwiftData
import SwiftUI

/// What letting go of a dragged card does.
enum FlashcardSwipe: Equatable {
    case left
    case right

    private static let distanceThreshold: CGFloat = 90

    /// `nil` when the drag was too short, so the card slides back. A quick flick counts through its predicted end.
    init?(translation: CGFloat, predictedTranslation: CGFloat, cardWidth: CGFloat) {
        let isLongEnough = abs(translation) > min(Self.distanceThreshold, cardWidth * 0.25)
        let isFlick = abs(predictedTranslation) > cardWidth * 0.5 && predictedTranslation * translation > 0
        guard isLongEnough || isFlick else { return nil }
        self = translation < 0 ? .left : .right
    }
}

/// Lays the current card and its neighbours side by side, so moving on slides like turning pages:
/// the next card waits on the right, the previous one on the left, and all follow the finger or mouse.
///
/// With progress tracking on, the card is sorted instead: it flies off to the right ("know") or
/// left ("still learning") and uncovers the next card underneath.
struct FlashcardPager: View {
    let deck: FlashcardDeck
    let contentScale: CGFloat
    /// Distance between neighbouring cards; wide enough to keep them outside the screen.
    let pageWidth: CGFloat
    /// Where the last sorted card went. Only used while tracking progress.
    let lastSortedSwipe: FlashcardSwipe
    /// Card that was left with its back showing: it keeps that side while it slides away.
    let departingFlippedCardID: PersistentIdentifier?
    let onFlip: () -> Void
    let onSwipe: (FlashcardSwipe) -> Void

    @State private var dragOffset: CGFloat = 0
    /// Decided at the start of a drag, so scrolling a long card up and down doesn't move it sideways.
    @State private var isHorizontalDrag: Bool?
    @GestureState private var isDragging = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(visibleSlots, id: \.cardID) { slot in
                    card(at: slot)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onFlip)
            #if os(macOS)
            // Words and buttons on the card would otherwise swallow a drag that starts on them.
            .highPriorityGesture(dragGesture(cardWidth: geometry.size.width))
            #else
            .gesture(dragGesture(cardWidth: geometry.size.width))
            #endif
        }
        // A cancelled drag never reaches `onEnded`.
        .onChange(of: isDragging) { _, isDragging in
            guard !isDragging else { return }
            isHorizontalDrag = nil
            if dragOffset != 0 { withMotionAwareAnimation(AppAnimation.cardSlide) { dragOffset = 0 } }
        }
    }

    // MARK: - Cards

    private struct Slot {
        let index: Int
        let card: Flashcard
        var cardID: PersistentIdentifier { card.persistentModelID }
    }

    private var visibleSlots: [Slot] {
        (deck.currentIndex - 1...deck.currentIndex + 1)
            .filter(deck.cards.indices.contains)
            .map { Slot(index: $0, card: deck.cards[$0]) }
    }

    private func card(at slot: Slot) -> some View {
        let distance = slot.index - deck.currentIndex
        let isCurrent = distance == 0
        let isWaitingUnderneath = deck.isTrackingProgress && distance > 0
        let offset = horizontalOffset(distance: distance)

        return FlippableCardView(
            card: slot.card,
            frontSide: deck.frontSide,
            isShowingBack: isCurrent ? deck.isShowingBack : slot.cardID == departingFlippedCardID,
            contentScale: contentScale
        )
        .overlay { if isCurrent { sortingHint } }
        .scaleEffect(isWaitingUnderneath ? 0.95 : 1)
        // Hidden at rest, or it would show behind the current card while that one flips.
        .opacity(isWaitingUnderneath && dragOffset == 0 ? 0 : 1)
        .animation(nil, value: deck.currentIndex)
        .rotationEffect(.degrees(deck.isTrackingProgress && distance <= 0 ? min(max(offset / 25, -20), 20) : 0))
        .offset(x: offset)
        .zIndex(Double(-distance))
        .transition(.identity)
        .allowsHitTesting(isCurrent)
        .accessibilityHidden(!isCurrent)
    }

    private func horizontalOffset(distance: Int) -> CGFloat {
        guard deck.isTrackingProgress else { return CGFloat(distance) * pageWidth + dragOffset }
        if distance == 0 { return dragOffset }
        guard distance < 0 else { return 0 }
        // Further than a page: the card is tilted, so its corner reaches further back.
        let exitDistance = pageWidth * 1.6
        return lastSortedSwipe == .right ? exitDistance : -exitDistance
    }

    @ViewBuilder
    private var sortingHint: some View {
        if deck.isTrackingProgress, abs(dragOffset) > 30 {
            let isKnown = dragOffset > 0
            let hintColor: Color = isKnown ? .green : .orange
            RoundedRectangle(cornerRadius: CornerRadius.xLarge)
                .strokeBorder(hintColor, lineWidth: 4)
                .overlay {
                    Text(isKnown ? String(localized: "flashcards.answer.known", bundle: .appLanguage) : String(localized: "learnStage.learning", bundle: .appLanguage))
                        .font(.title.bold())
                        .foregroundStyle(hintColor)
                }
                .opacity(min(Double(abs(dragOffset) / 110), 1))
                .allowsHitTesting(false)
        }
    }

    // MARK: - Dragging

    private func dragGesture(cardWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { value in
                let isHorizontal = isHorizontalDrag ?? (abs(value.translation.width) > abs(value.translation.height))
                isHorizontalDrag = isHorizontal
                guard isHorizontal else { return }
                dragOffset = resisted(value.translation.width)
            }
            .onEnded { value in
                defer { isHorizontalDrag = nil }
                guard isHorizontalDrag == true else { return }
                let swipe = FlashcardSwipe(
                    translation: value.translation.width,
                    predictedTranslation: value.predictedEndTranslation.width,
                    cardWidth: cardWidth
                )
                // Same animation for both changes, so the cards continue from where they were let go.
                withMotionAwareAnimation(AppAnimation.cardSlide) {
                    dragOffset = 0
                    if let swipe { onSwipe(swipe) }
                }
            }
    }

    /// There is nothing before the first card, so it only gives a little.
    private func resisted(_ translation: CGFloat) -> CGFloat {
        let isPullingBeforeFirstCard = translation > 0 && !deck.canGoBack && !deck.isTrackingProgress
        return isPullingBeforeFirstCard ? translation / 4 : translation
    }
}
