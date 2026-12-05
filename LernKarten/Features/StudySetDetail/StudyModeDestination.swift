import SwiftUI

/// Routes a `StudyMode` to its screen.
struct StudyModeDestination: View {
    let mode: StudyMode
    let studySet: StudySet

    var body: some View {
        Group {
            switch mode {
            case .flashcards: FlashcardsView(studySet: studySet)
            case .learn: LearnView(studySet: studySet)
            case .write: WriteView(studySet: studySet)
            case .match: MatchView(studySet: studySet)
            case .test: TestView(studySet: studySet)
            }
        }
        .tracksStudyTime(for: mode)
        .navigationTitle(mode.title)
        .inlineNavigationTitleDisplay()
    }
}
