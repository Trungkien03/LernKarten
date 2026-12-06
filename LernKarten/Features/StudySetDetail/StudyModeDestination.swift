import SwiftUI

/// Routes a `StudyMode` to its screen, for a study set or the Review list.
struct StudyModeDestination: View {
    let mode: StudyMode
    let source: StudySource

    var body: some View {
        Group {
            switch mode {
            case .flashcards: FlashcardsView(source: source)
            case .learn: LearnView(source: source)
            case .write: WriteView(source: source)
            case .match: MatchView(source: source)
            case .test: TestView(source: source)
            }
        }
        .tracksStudyTime(for: mode)
        .navigationTitle(mode.title)
        .inlineNavigationTitleDisplay()
    }
}
