import SwiftUI

struct MatchView: View {
    private let source: StudySource
    @State private var game: MatchGame
    @State private var isNewBestTime = false
    @State private var bestMatchDuration: Double?

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: Spacing.small)]

    /// `game` is created once when the screen opens (see `StudyModeDestination`).
    init(source: StudySource, game: MatchGame) {
        self.source = source
        _game = State(initialValue: game)
        _bestMatchDuration = State(initialValue: source.bestMatchDuration)
    }

    var body: some View {
        Group {
            switch game.phase {
            case .ready: readyView
            case .playing: playingView.transition(.opacity)
            case .finished: finishedView.transition(.opacity)
            }
        }
        .motionAwareAnimation(AppAnimation.standard, value: game.phase)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.screenBackground)
        .task(id: game.mismatchedTileIDs) {
            guard !game.mismatchedTileIDs.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            game.clearMismatchHighlight()
        }
        .onChange(of: game.phase) { _, newPhase in
            if newPhase == .finished { saveBestTime() }
        }
        #if DEBUG
        .task {
            guard ScreenshotDemoData.isShowing(.match), game.phase == .ready else { return }
            game.start()
        }
        #endif
        .onChange(of: game.matchCount) { _, newMatchCount in
            if newMatchCount > 0, let term = game.lastMatchedTerm {
                SpeechService.shared.speakCorrectAnswer(term: term)
            }
        }
        .onDisappear { SpeechService.shared.stop() }
        .hapticFeedback(.success, trigger: game.matchCount)
        .hapticFeedback(.failure, trigger: game.mismatchCount)
        .hapticFeedback(.celebration, trigger: game.phase == .finished)
    }

    private var readyView: some View {
        StudyCompletionView(
            systemImage: "square.grid.3x2.fill",
            title: String(localized: "match.intro.title", bundle: .appLanguage),
            message: readyMessage
        ) {
            if let bestMatchDuration {
                Text("match.record.best \(bestMatchDuration.stopwatchText)")
                    .font(.headline)
            }
            if game.hasEnoughCards, game.playedCardCount > 0 {
                deckProgress
            }
            Button("match.action.start") { withMotionAwareAnimation { game.start() } }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!game.hasEnoughCards)
                .keyboardShortcut(.defaultAction)
        }
    }

    private var playingView: some View {
        VStack(spacing: Spacing.medium) {
            TimelineView(.periodic(from: .now, by: 0.1)) { context in
                Text(game.elapsedDuration(at: context.date).stopwatchText)
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .contentTransition(.numericText())
            }
            ScrollView {
                LazyVGrid(columns: columns, spacing: Spacing.small) {
                    ForEach(game.tiles) { tile in
                        MatchTileView(
                            tile: tile,
                            displayState: displayState(for: tile),
                            shakeCount: game.mismatchCount
                        ) {
                            game.select(tile)
                        }
                    }
                }
                .frame(maxWidth: ContentWidth.grid)
                .frame(maxWidth: .infinity)
                .scenePadding(.horizontal)
                .padding(.bottom, Spacing.large)
            }
        }
        .padding(.top, Spacing.large)
    }

    private var finishedView: some View {
        StudyCompletionView(
            systemImage: isNewBestTime ? "crown.fill" : "timer",
            title: game.finalDuration.map { String(localized: "match.finished.time \($0.stopwatchText)", bundle: .appLanguage) } ?? String(localized: "match.finished.title", bundle: .appLanguage),
            message: isNewBestTime
                ? String(localized: "match.record.new", bundle: .appLanguage)
                : String(localized: "match.record.yours \(bestTimeText)", bundle: .appLanguage)
        ) {
            if game.totalCardCount > game.pairCount {
                deckProgress
            }
            Button {
                withMotionAwareAnimation { game.start() }
            } label: {
                if game.playedCardCount >= game.totalCardCount {
                    Text("match.action.playAgain")
                } else {
                    Text("match.action.nextGame")
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var readyMessage: String {
        guard game.hasEnoughCards else {
            return String(localized: "match.empty.message", bundle: .appLanguage)
        }
        return game.hasPenalty
            ? String(localized: "match.intro.messageWithPenalty", bundle: .appLanguage)
            : String(localized: "match.intro.message", bundle: .appLanguage)
    }

    /// How far the games have gone through the whole deck, e.g. "Đã ghép 12/40 thẻ".
    private var deckProgress: some View {
        VStack(spacing: Spacing.xSmall) {
            Text("match.progress.matched \(game.playedCardCount) \(game.totalCardCount)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            StudyProgressBar(
                segments: [.init(value: game.playedCardCount, color: .green)],
                total: game.totalCardCount
            )
            .frame(maxWidth: 240)
            if game.playedCardCount > 0, game.phase == .ready {
                Button("match.action.startOver") { withMotionAwareAnimation { game.resetDeckProgress() } }
                    .font(.subheadline)
                    .buttonStyle(.borderless)
            }
        }
    }

    private var bestTimeText: String {
        bestMatchDuration?.stopwatchText ?? "—"
    }

    private func displayState(for tile: MatchTile) -> MatchTileView.DisplayState {
        if game.matchedTileIDs.contains(tile.id) { return .matched }
        if game.mismatchedTileIDs.contains(tile.id) { return .mismatched }
        if game.selectedTileID == tile.id { return .selected }
        return .normal
    }

    private func saveBestTime() {
        guard let finalDuration = game.finalDuration else { return }
        if let bestMatchDuration, bestMatchDuration <= finalDuration {
            isNewBestTime = false
        } else {
            source.bestMatchDuration = finalDuration
            bestMatchDuration = finalDuration
            isNewBestTime = true
        }
    }
}
