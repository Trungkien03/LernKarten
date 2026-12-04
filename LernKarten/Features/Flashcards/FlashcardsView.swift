import SwiftUI

/// Quizlet-style flashcards: flip, swipe, shuffle and optional know / still-learning tracking.
/// Adapts to portrait, landscape and short screens (e.g. a foldable's cover display).
struct FlashcardsView: View {
    private static let swipeThreshold: CGFloat = 110
    private static let flyOutDistance: CGFloat = 900

    @State private var deck: FlashcardDeck
    @State private var dragOffset: CGSize = .zero
    @State private var hapticTrigger = HapticTrigger()
    @FocusState private var isDeckFocused: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionEnabled

    init(studySet: StudySet) {
        _deck = State(initialValue: FlashcardDeck(cards: studySet.orderedCards))
    }

    /// Short screens (iPhone landscape, small cover displays) put the controls beside the card.
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        content
            .scenePadding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.screenBackground)
            .focusable()
            .focusEffectDisabled()
            .focused($isDeckFocused)
            .onAppear {
                isDeckFocused = true
                speakTermIfNeeded()
            }
            .onKeyPress(.space) {
                flip()
                return .handled
            }
            .onKeyPress(.rightArrow) {
                advance(markingAsKnown: true)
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
                "Không có thẻ",
                systemImage: "rectangle.on.rectangle.slash",
                description: Text(deck.isStarredOnly ? "Chưa có thẻ nào được gắn sao." : "Hãy thêm thẻ vào học phần.")
            )
        } else if deck.isFinished {
            finishedView
                .transition(.opacity)
        } else if let currentCard = deck.currentCard {
            let mainLayout = isCompactHeight
                ? AnyLayout(HStackLayout(spacing: Spacing.large))
                : AnyLayout(VStackLayout(spacing: Spacing.large))

            VStack(spacing: Spacing.medium) {
                progressHeader
                mainLayout {
                    cardStack(for: currentCard)
                    controls
                }
            }
            .frame(maxWidth: ContentWidth.flashcard + (isCompactHeight ? 200 : 0))
        }
    }

    // MARK: - Subviews

    private func cardStack(for currentCard: Flashcard) -> some View {
        FlippableCardView(card: currentCard, frontSide: deck.frontSide, isShowingBack: deck.isShowingBack)
            .id(currentCard.persistentModelID)
            .transition(
                isReduceMotionEnabled
                    ? .opacity
                    : .asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .opacity)
            )
            .frame(maxHeight: 520)
            .offset(x: dragOffset.width)
            .rotationEffect(.degrees(Double(dragOffset.width / 25)))
            .overlay { swipeHintOverlay }
            .onTapGesture(perform: flip)
            .gesture(swipeGesture)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Chạm hai lần để lật thẻ")
            .accessibilityAction(named: "Thẻ tiếp theo") { advance(markingAsKnown: true) }
            .accessibilityAction(named: "Thẻ trước") { goBack() }
    }

    private var progressHeader: some View {
        VStack(spacing: Spacing.xSmall) {
            HStack(spacing: Spacing.small) {
                if deck.isTrackingProgress {
                    Label("\(deck.stillLearningCards.count)", systemImage: "arrow.uturn.backward")
                        .foregroundStyle(.orange)
                        .accessibilityLabel("Đang học: \(deck.stillLearningCards.count)")
                }
                Spacer(minLength: Spacing.xSmall)
                Text("\(deck.currentIndex + 1) / \(deck.cards.count)")
                    .font(.headline.monospacedDigit())
                Spacer(minLength: Spacing.xSmall)
                if deck.isTrackingProgress {
                    Label("\(deck.knownCardCount)", systemImage: "checkmark")
                        .foregroundStyle(.green)
                        .accessibilityLabel("Đã biết: \(deck.knownCardCount)")
                }
            }
            .font(.subheadline.weight(.semibold))
            .contentTransition(.numericText())
            ProgressView(value: Double(deck.currentIndex), total: Double(max(deck.cards.count, 1)))
        }
        .motionAwareAnimation(AppAnimation.standard, value: deck.currentIndex)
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
                    Label("Đang học", systemImage: "arrow.uturn.backward")
                        .frame(minWidth: 120)
                }
                .tint(.orange)
                Button {
                    advance(markingAsKnown: true)
                } label: {
                    Label("Đã biết", systemImage: "checkmark")
                        .frame(minWidth: 120)
                }
                .tint(.green)
            } else {
                Button(action: goBack) {
                    Image(systemName: "chevron.left").frame(width: HitTarget.minimum)
                }
                .disabled(!deck.canGoBack)
                .accessibilityLabel("Thẻ trước")
                Button(action: flip) {
                    Image(systemName: "arrow.triangle.2.circlepath").frame(width: HitTarget.minimum)
                }
                .accessibilityLabel("Lật thẻ")
                Button {
                    advance(markingAsKnown: true)
                } label: {
                    Image(systemName: "chevron.right").frame(width: HitTarget.minimum)
                }
                .accessibilityLabel("Thẻ tiếp theo")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    @ViewBuilder
    private var swipeHintOverlay: some View {
        if deck.isTrackingProgress, abs(dragOffset.width) > 30 {
            let isKnownSwipe = dragOffset.width > 0
            let hintColor: Color = isKnownSwipe ? .green : .orange
            RoundedRectangle(cornerRadius: CornerRadius.xLarge)
                .strokeBorder(hintColor, lineWidth: 4)
                .overlay {
                    Text(isKnownSwipe ? "Đã biết" : "Đang học")
                        .font(.title.bold())
                        .foregroundStyle(hintColor)
                }
                .offset(x: dragOffset.width)
                .rotationEffect(.degrees(Double(dragOffset.width / 25)))
                .opacity(min(Double(abs(dragOffset.width) / Self.swipeThreshold), 1))
                .allowsHitTesting(false)
        }
    }

    private var finishedView: some View {
        StudyCompletionView(
            systemImage: "party.popper",
            title: "Bạn đã ôn hết thẻ!",
            message: deck.isTrackingProgress
                ? "Đã biết \(deck.knownCardCount) thẻ · Đang học \(deck.stillLearningCards.count) thẻ"
                : "Bạn đã xem qua \(deck.cards.count) thẻ."
        ) {
            if !deck.stillLearningCards.isEmpty {
                Button("Ôn lại \(deck.stillLearningCards.count) thẻ đang học") {
                    withMotionAwareAnimation { deck.reviewStillLearningCards() }
                }
                .buttonStyle(.borderedProminent)
            }
            Button("Bắt đầu lại") { withMotionAwareAnimation { deck.restart() } }
                .buttonStyle(.bordered)
        }
    }

    @ToolbarContentBuilder
    private var optionsMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Toggle("Trộn thẻ", systemImage: "shuffle", isOn: $deck.isShuffled)
                Toggle("Chỉ học thẻ gắn sao", systemImage: "star", isOn: $deck.isStarredOnly)
                Toggle("Theo dõi tiến độ", systemImage: "checklist", isOn: $deck.isTrackingProgress)
                Toggle("Tự động phát âm", systemImage: "speaker.wave.2", isOn: $deck.isAutoSpeaking)
                Picker("Mặt trước", selection: $deck.frontSide) {
                    ForEach(FlashcardFrontSide.allCases) { side in
                        Text(side.title).tag(side)
                    }
                }
                Divider()
                Button("Bắt đầu lại", systemImage: "arrow.counterclockwise") {
                    withMotionAwareAnimation { deck.restart() }
                }
            } label: {
                Label("Tùy chọn", systemImage: "slider.horizontal.3")
            }
        }
    }

    // MARK: - Interaction

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in dragOffset = value.translation }
            .onEnded { value in
                let horizontalTranslation = value.translation.width
                if horizontalTranslation > Self.swipeThreshold {
                    flyOut(towardsTrailingEdge: true) { advance(markingAsKnown: true) }
                } else if horizontalTranslation < -Self.swipeThreshold {
                    flyOut(towardsTrailingEdge: false) {
                        if deck.isTrackingProgress {
                            advance(markingAsKnown: false)
                        } else {
                            goBack()
                        }
                    }
                } else {
                    withMotionAwareAnimation { dragOffset = .zero }
                }
            }
    }

    /// Throws the card off-screen, then shows the next one.
    private func flyOut(towardsTrailingEdge: Bool, then completeSwipe: @escaping () -> Void) {
        guard !isReduceMotionEnabled else {
            dragOffset = .zero
            completeSwipe()
            return
        }
        withAnimation(.easeIn(duration: 0.18)) {
            dragOffset.width = towardsTrailingEdge ? Self.flyOutDistance : -Self.flyOutDistance
        } completion: {
            dragOffset = .zero
            completeSwipe()
        }
    }

    private func flip() {
        deck.flip()
        hapticTrigger.fire(.cardFlip)
    }

    private func goBack() {
        guard deck.canGoBack else { return }
        withMotionAwareAnimation { deck.goToPreviousCard() }
        hapticTrigger.fire(.selection)
    }

    /// Right swipe / → : "know" in tracking mode, otherwise next card.
    private func advance(markingAsKnown isKnown: Bool) {
        withMotionAwareAnimation {
            if deck.isTrackingProgress {
                deck.markCurrentCard(asKnown: isKnown)
            } else {
                deck.goToNextCard()
            }
        }
        hapticTrigger.fire(deck.isTrackingProgress && isKnown ? .success : .selection)
    }

    private func speakTermIfNeeded() {
        guard deck.isAutoSpeaking, deck.isTermSideVisible, let currentCard = deck.currentCard else { return }
        SpeechService.shared.speak(SpeakableText(currentCard.term, language: .german))
    }
}
