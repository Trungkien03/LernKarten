import SwiftData
import SwiftUI

/// Quizlet-style flashcards: flip, swipe, shuffle and optional know / still-learning tracking.
/// Adapts to portrait, landscape and short screens (e.g. a foldable's cover display).
struct FlashcardsView: View {
    // Layout metrics used to size the card from the space that is left.
    private static let maximumCardWidth: CGFloat = 1200
    private static let progressHeaderHeight: CGFloat = 44
    private static let bottomControlsHeight: CGFloat = 56
    private static let sideControlsWidth: CGFloat = 160
    /// Card size that renders text at scale 1 (a phone-sized card).
    private static let referenceCardSize = CGSize(width: 440, height: 360)
    private static let maximumContentScale: CGFloat = 2.2

    @State private var deck: FlashcardDeck
    @State private var lastSortedSwipe = FlashcardSwipe.right
    @State private var departingFlippedCardID: PersistentIdentifier?
    @State private var hapticTrigger = HapticTrigger()
    @FocusState private var isDeckFocused: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionEnabled

    /// The deck is created once when the screen opens (see `StudyModeDestination`):
    /// creating it remembers the position on the study set, so it must not run on every redraw.
    init(deck: FlashcardDeck) {
        _deck = State(initialValue: deck)
    }

    /// Short screens (iPhone landscape, small cover displays) put the controls beside the card.
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        content
            .scenePadding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Neighbouring cards wait just outside the screen.
            .clipped()
            .background(Color.screenBackground)
            .focusable()
            .focusEffectDisabled()
            .focused($isDeckFocused)
            .onAppear {
                isDeckFocused = true
                speakTermIfNeeded()
            }
            #if DEBUG
            .task {
                guard ScreenshotDemoData.isShowing(.flashcardBack) else { return }
                try? await Task.sleep(for: .milliseconds(600))
                flip()
            }
            #endif
            .onKeyPress(.space) {
                flip()
                return .handled
            }
            .onKeyPress(.rightArrow) {
                advance(markingAsKnown: true)
                return .handled
            }
            .onKeyPress(characters: CharacterSet(charactersIn: "lL")) { _ in
                speakVisibleSide()
                return .handled
            }
            .onKeyPress(.leftArrow) {
                if deck.isTrackingProgress {
                    advance(markingAsKnown: false)
                } else {
                    goBack()
                }
                return .handled
            }
            .toolbar { optionsMenu }
            .hapticFeedback(hapticTrigger)
            .speakCommand(deck.currentCard == nil || deck.isFinished ? nil : { speakVisibleSide() })
            .onChange(of: deck.currentIndex) { speakTermIfNeeded() }
            .onChange(of: deck.isShowingBack) { speakTermIfNeeded() }
            .onChange(of: deck.isAutoSpeaking) { speakTermIfNeeded() }
            .onChange(of: deck.isFinished) { _, isFinished in
                if isFinished { hapticTrigger.fire(.celebration) }
            }
            .onDisappear { SpeechService.shared.stop() }
    }

    @ViewBuilder
    private var content: some View {
        if deck.cards.isEmpty {
            ContentUnavailableView(
                String(localized: "study.empty.noCards", bundle: .appLanguage),
                systemImage: "rectangle.on.rectangle.slash",
                description: Text(deck.isStarredOnly ? String(localized: "flashcards.empty.noStarred", bundle: .appLanguage) : String(localized: "flashcards.empty.addCards", bundle: .appLanguage))
            )
        } else if deck.isFinished {
            finishedView
                .transition(isReduceMotionEnabled ? .opacity : .move(edge: .trailing))
        } else {
            GeometryReader { geometry in
                let cardSize = Self.cardSize(in: geometry.size, isCompactHeight: isCompactHeight)
                let mainLayout = isCompactHeight
                    ? AnyLayout(HStackLayout(spacing: Spacing.large))
                    : AnyLayout(VStackLayout(spacing: Spacing.large))

                VStack(spacing: Spacing.medium) {
                    progressHeader
                        .frame(width: isCompactHeight ? nil : cardSize.width)
                    mainLayout {
                        cardPager(
                            contentScale: Self.contentScale(for: cardSize),
                            pageWidth: geometry.size.width + 2 * Spacing.xxLarge
                        )
                            .frame(width: cardSize.width, height: cardSize.height)
                            // Sits over the card's hint line so it never hides the position counter.
                            .overlay(alignment: .bottom) {
                                resumeBanner.padding(Spacing.medium)
                            }
                        controls
                            .zIndex(1)
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .transition(isReduceMotionEnabled ? .opacity : .move(edge: .leading))
        }
    }

    // MARK: - Subviews

    private func cardPager(contentScale: CGFloat, pageWidth: CGFloat) -> some View {
        FlashcardPager(
            deck: deck,
            contentScale: contentScale,
            pageWidth: pageWidth,
            lastSortedSwipe: lastSortedSwipe,
            departingFlippedCardID: departingFlippedCardID,
            onFlip: flip,
            onSwipe: handleSwipe
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: String(localized: "flashcards.action.flip", bundle: .appLanguage), flip)
        .accessibilityAction(named: String(localized: "flashcards.action.next", bundle: .appLanguage)) { advance(markingAsKnown: true) }
        .accessibilityAction(named: String(localized: "flashcards.action.previous", bundle: .appLanguage)) { goBack() }
    }

    private var progressHeader: some View {
        VStack(spacing: Spacing.xSmall) {
            HStack(spacing: Spacing.small) {
                if deck.isTrackingProgress {
                    Label("\(deck.stillLearningCards.count)", systemImage: "arrow.uturn.backward")
                        .foregroundStyle(.orange)
                        .accessibilityLabel("flashcards.progress.learningCount \(deck.stillLearningCards.count)")
                }
                Spacer(minLength: Spacing.xSmall)
                Text("\(deck.currentIndex + 1) / \(deck.cards.count)")
                    .font(.headline.monospacedDigit())
                Spacer(minLength: Spacing.xSmall)
                if deck.isTrackingProgress {
                    Label("\(deck.knownCardCount)", systemImage: "checkmark")
                        .foregroundStyle(.green)
                        .accessibilityLabel("flashcards.progress.knownCount \(deck.knownCardCount)")
                }
            }
            .font(.subheadline.weight(.semibold))
            .contentTransition(.numericText())
            ProgressView(value: Double(deck.currentIndex), total: Double(max(deck.cards.count, 1)))
            FlashcardStatsRow(
                viewedCardCount: deck.viewedCardCount,
                totalCardCount: deck.totalCardCount,
                remainingCardCount: deck.remainingCardCount,
                previousSessionDate: deck.previousSessionDate
            )
        }
        .motionAwareAnimation(AppAnimation.standard, value: deck.currentIndex)
    }

    @ViewBuilder
    private var resumeBanner: some View {
        if let resumedCardNumber = deck.resumedCardNumber {
            HStack(spacing: Spacing.small) {
                Label("flashcards.resume.message \(resumedCardNumber)", systemImage: "bookmark.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: Spacing.xSmall)
                Button("flashcards.action.startOver") {
                    withMotionAwareAnimation { deck.restart() }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button {
                    withMotionAwareAnimation { deck.dismissResumeNotice() }
                } label: {
                    Image(systemName: "xmark")
                        .accessibilityLabel("common.close")
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task {
                try? await Task.sleep(for: .seconds(5))
                withMotionAwareAnimation { deck.dismissResumeNotice() }
            }
        }
    }

    private var controls: some View {
        let controlsLayout = isCompactHeight
            ? AnyLayout(VStackLayout(spacing: Spacing.small))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))

        return controlsLayout {
            if deck.isTrackingProgress {
                Button {
                    advance(markingAsKnown: false)
                } label: {
                    Label("learnStage.learning", systemImage: "arrow.uturn.backward")
                        .frame(minWidth: 120)
                }
                .tint(.orange)
                Button {
                    advance(markingAsKnown: true)
                } label: {
                    Label("flashcards.answer.known", systemImage: "checkmark")
                        .frame(minWidth: 120)
                }
                .tint(.green)
            } else {
                Button(action: goBack) {
                    Image(systemName: "chevron.left").frame(width: HitTarget.minimum)
                }
                .disabled(!deck.canGoBack)
                .accessibilityLabel("flashcards.action.previous")
                Button(action: flip) {
                    Image(systemName: "arrow.triangle.2.circlepath").frame(width: HitTarget.minimum)
                }
                .accessibilityLabel("flashcards.action.flip")
                Button {
                    advance(markingAsKnown: true)
                } label: {
                    Image(systemName: "chevron.right").frame(width: HitTarget.minimum)
                }
                .accessibilityLabel("flashcards.action.next")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    private var finishedView: some View {
        StudyCompletionView(
            systemImage: "party.popper",
            title: String(localized: "flashcards.finished.title", bundle: .appLanguage),
            message: deck.isTrackingProgress
                ? String(localized: "flashcards.finished.knownAndLearning \(deck.knownCardCount) \(deck.stillLearningCards.count)", bundle: .appLanguage)
                : String(localized: "flashcards.finished.viewedCount \(deck.cards.count)", bundle: .appLanguage)
        ) {
            if !deck.stillLearningCards.isEmpty {
                Button("flashcards.finished.reviewLearning \(deck.stillLearningCards.count)") {
                    withMotionAwareAnimation { deck.reviewStillLearningCards() }
                }
                .buttonStyle(.borderedProminent)
            }
            Button("study.action.restart") { withMotionAwareAnimation { deck.restart() } }
                .buttonStyle(.bordered)
        }
    }

    @ToolbarContentBuilder
    private var optionsMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Toggle("study.options.shuffle", systemImage: "shuffle", isOn: $deck.isShuffled)
                if deck.offersStarredOnly {
                    Toggle("study.options.starredOnly", systemImage: "star", isOn: $deck.isStarredOnly)
                }
                Toggle("flashcards.options.trackProgress", systemImage: "checklist", isOn: $deck.isTrackingProgress)
                Toggle("flashcards.options.autoPronounce", systemImage: "speaker.wave.2", isOn: $deck.isAutoSpeaking)
                Picker("flashcards.options.frontSide", selection: $deck.frontSide) {
                    ForEach(FlashcardFrontSide.allCases) { side in
                        Text(side.title).tag(side)
                    }
                }
                Divider()
                Button("flashcards.action.backToFirst", systemImage: "arrow.counterclockwise") {
                    withMotionAwareAnimation { deck.restart() }
                }
                Button("flashcards.action.clearHistory", systemImage: "eye.slash", role: .destructive) {
                    withMotionAwareAnimation { deck.clearHistory() }
                }
            } label: {
                Label("common.options", systemImage: "slider.horizontal.3")
            }
        }
    }

    // MARK: - Sizing

    /// Fills the space left after the header and controls with a pleasant card shape:
    /// taller than wide on portrait screens, landscape on wide windows, never wider than `maximumCardWidth`.
    static func cardSize(in containerSize: CGSize, isCompactHeight: Bool) -> CGSize {
        let availableWidth = isCompactHeight
            ? containerSize.width - sideControlsWidth - Spacing.large
            : containerSize.width
        let availableHeight = isCompactHeight
            ? containerSize.height - progressHeaderHeight - Spacing.medium
            : containerSize.height - progressHeaderHeight - bottomControlsHeight - Spacing.medium - Spacing.large

        let cardWidth = min(availableWidth, maximumCardWidth)
        let isPortraitContainer = containerSize.height > containerSize.width
        let maximumHeightRatio: CGFloat = isPortraitContainer ? 1.3 : 0.85
        let cardHeight = min(availableHeight, cardWidth * maximumHeightRatio)
        return CGSize(width: max(cardWidth, 0), height: max(cardHeight, 0))
    }

    /// Text grows with whichever card dimension is tighter, so long words never overflow.
    static func contentScale(for cardSize: CGSize) -> CGFloat {
        let widthScale = cardSize.width / referenceCardSize.width
        let heightScale = cardSize.height / referenceCardSize.height
        return min(max(min(widthScale, heightScale), 1), maximumContentScale)
    }

    // MARK: - Interaction

    /// Dragging left turns to the next card and right back to the previous one, like the pages of a book.
    /// While tracking progress, right means "know" and left "still learning".
    private func handleSwipe(_ swipe: FlashcardSwipe) {
        if deck.isTrackingProgress {
            advance(markingAsKnown: swipe == .right)
        } else if swipe == .left {
            advance(markingAsKnown: true)
        } else {
            goBack()
        }
    }

    private func flip() {
        deck.flip()
        hapticTrigger.fire(.cardFlip)
    }

    private func goBack() {
        guard deck.canGoBack else { return }
        slide { deck.goToPreviousCard() }
        hapticTrigger.fire(.selection)
    }

    /// →: "know" in tracking mode, otherwise next card.
    private func advance(markingAsKnown isKnown: Bool) {
        if deck.isTrackingProgress {
            lastSortedSwipe = isKnown ? .right : .left
        }
        slide {
            if deck.isTrackingProgress {
                deck.markCurrentCard(asKnown: isKnown)
            } else {
                deck.goToNextCard()
            }
        }
        hapticTrigger.fire(deck.isTrackingProgress && isKnown ? .success : .selection)
    }

    /// Changes the card with the page-turning animation.
    private func slide(_ changeCard: () -> Void) {
        let flippedCardID = deck.isShowingBack ? deck.currentCard?.persistentModelID : nil
        departingFlippedCardID = flippedCardID
        withMotionAwareAnimation(AppAnimation.cardSlide, changeCard)
        guard flippedCardID != nil else { return }
        // Turn the card back to its front once it is out of sight.
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            if departingFlippedCardID == flippedCardID { departingFlippedCardID = nil }
        }
    }

    /// ⌘L / L: reads the term on the front, the German example (or the meaning) on the back.
    private func speakVisibleSide() {
        guard let currentCard = deck.currentCard else { return }
        if deck.isTermSideVisible {
            SpeechService.shared.speak(SpeakableText(currentCard.term, language: .german))
        } else if let exampleSentence = currentCard.exampleSentence {
            SpeechService.shared.speak(SpeakableText(exampleSentence, language: .german))
        } else {
            SpeechService.shared.speak(SpeakableText(
                currentCard.meaning,
                language: LanguageDetector.definitionSpeechLanguage(of: currentCard.meaning)
            ))
        }
    }

    private func speakTermIfNeeded() {
        guard deck.isAutoSpeaking, deck.isTermSideVisible, let currentCard = deck.currentCard else { return }
        SpeechService.shared.speak(SpeakableText(currentCard.term, language: .german))
    }
}
