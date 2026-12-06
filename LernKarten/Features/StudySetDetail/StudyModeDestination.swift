import SwiftUI

/// Routes a `StudyMode` to its screen, for a study set or the Review list.
///
/// Each mode's session is created once, when the screen appears. SwiftUI rebuilds this view
/// whenever the screen behind it redraws, so creating sessions in an initializer would rebuild
/// them (and their side effects, like remembering the Flashcards position) again and again.
struct StudyModeDestination: View {
    let mode: StudyMode
    let source: StudySource

    var body: some View {
        Group {
            switch mode {
            case .flashcards:
                CreatedOnAppear { FlashcardDeck(source: source) } content: { FlashcardsView(deck: $0) }
            case .learn:
                CreatedOnAppear { LearnView.makeSession(for: source) } content: { LearnView(source: source, session: $0) }
            case .write:
                CreatedOnAppear { WriteView.makeSession(for: source) } content: { WriteView(source: source, session: $0) }
            case .match:
                CreatedOnAppear { MatchGame(source: source) } content: { MatchView(source: source, game: $0) }
            case .test:
                CreatedOnAppear { TestSession.resumed(cards: source.cards, resumeKey: source.resumeKey) } content: {
                    TestView(source: source, resumedSession: $0)
                }
            }
        }
        .tracksStudyTime(for: mode)
        .navigationTitle(mode.title)
        .inlineNavigationTitleDisplay()
    }
}

/// Builds a value the first time the view appears and keeps it for the life of the screen.
private struct CreatedOnAppear<Value, Content: View>: View {
    let make: () -> Value
    @ViewBuilder let content: (Value) -> Content

    @State private var value: Box?

    /// Wraps the value so an optional result (like "no saved test") still counts as created.
    private struct Box {
        let value: Value
    }

    var body: some View {
        if let value {
            content(value.value)
        } else {
            Color.screenBackground
                .onAppear { value = Box(value: make()) }
        }
    }
}
