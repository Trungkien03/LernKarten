import SwiftUI

extension View {
    /// Inline navigation title on iOS; no-op on macOS where the modifier doesn't exist.
    func inlineNavigationTitleDisplay() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Disables auto-capitalisation and autocorrection for answer fields.
    func answerInputStyle() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        #else
        autocorrectionDisabled()
        #endif
    }

    /// Gives sheets a sensible size on macOS, where they otherwise shrink to fit.
    func macSheetFrame(minWidth: CGFloat = 520, minHeight: CGFloat = 560) -> some View {
        #if os(macOS)
        frame(minWidth: minWidth, idealWidth: minWidth + 80, minHeight: minHeight, idealHeight: minHeight + 80)
        #else
        self
        #endif
    }

    /// Lifts the view under the iPad pointer; macOS has no equivalent hover effect.
    func iPadPointerLiftEffect() -> some View {
        #if os(iOS)
        hoverEffect(.lift)
        #else
        self
        #endif
    }
}
