import SwiftUI

struct MatchView: View {
    @Bindable var studySet: StudySet
    @State private var game: MatchGame
    @State private var isNewBestTime = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: Spacing.small)]

    init(studySet: StudySet) {
        self.studySet = studySet
        _game = State(initialValue: MatchGame(cards: studySet.orderedCards))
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
            title: String(localized: "Sẵn sàng chơi?", bundle: .appLanguage),
            message: game.hasEnoughCards
                ? String(localized: "Ghép tất cả thuật ngữ với định nghĩa nhanh nhất có thể. Mỗi lần ghép sai bị cộng 1 giây.", bundle: .appLanguage)
                : String(localized: "Cần ít nhất 2 thẻ để chơi Ghép thẻ.", bundle: .appLanguage)
        ) {
            if let bestMatchDuration = studySet.bestMatchDuration {
                Text("Kỷ lục: \(bestMatchDuration.stopwatchText)")
                    .font(.headline)
            }
            Button("Bắt đầu") { withMotionAwareAnimation { game.start() } }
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
            title: game.finalDuration.map { String(localized: "Hoàn thành trong \($0.stopwatchText)", bundle: .appLanguage) } ?? String(localized: "Hoàn thành!", bundle: .appLanguage),
            message: isNewBestTime
                ? String(localized: "Kỷ lục mới! 🎉", bundle: .appLanguage)
                : String(localized: "Kỷ lục của bạn: \(bestTimeText)", bundle: .appLanguage)
        ) {
            Button("Chơi lại") { withMotionAwareAnimation { game.start() } }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    private var bestTimeText: String {
        studySet.bestMatchDuration?.stopwatchText ?? "—"
    }

    private func displayState(for tile: MatchTile) -> MatchTileView.DisplayState {
        if game.matchedTileIDs.contains(tile.id) { return .matched }
        if game.mismatchedTileIDs.contains(tile.id) { return .mismatched }
        if game.selectedTileID == tile.id { return .selected }
        return .normal
    }

    private func saveBestTime() {
        guard let finalDuration = game.finalDuration else { return }
        if let bestMatchDuration = studySet.bestMatchDuration, bestMatchDuration <= finalDuration {
            isNewBestTime = false
        } else {
            studySet.bestMatchDuration = finalDuration
            isNewBestTime = true
        }
    }
}
