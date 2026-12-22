import SwiftUI

/// The "speak" action of whichever study screen is currently on screen.
struct SpeakAction {
    let perform: () -> Void
}

private struct SpeakActionKey: FocusedValueKey {
    typealias Value = SpeakAction
}

extension FocusedValues {
    var speakAction: SpeakAction? {
        get { self[SpeakActionKey.self] }
        set { self[SpeakActionKey.self] = newValue }
    }
}

/// Menu-bar commands (macOS) and hardware-keyboard commands (iPadOS, shown when holding ⌘).
struct StudyCommands: Commands {
    static let speakShortcut = KeyboardShortcut("l", modifiers: .command)

    @FocusedValue(\.speakAction) private var speakAction

    var body: some Commands {
        CommandMenu("study.menu.title") {
            Button("speech.pronounce") {
                speakAction?.perform()
            }
            .keyboardShortcut(Self.speakShortcut)
            .disabled(speakAction == nil)
        }
    }
}

extension View {
    /// Registers what ⌘L (and the "Học tập → Nghe phát âm" menu item) speaks on this screen.
    /// Pass `nil` while speaking would give away the answer.
    func speakCommand(_ perform: (() -> Void)?) -> some View {
        focusedSceneValue(\.speakAction, perform.map(SpeakAction.init(perform:)))
    }
}
