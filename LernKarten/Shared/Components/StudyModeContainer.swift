import SwiftUI

/// Common layout for study screens: platform margins, consistent vertical rhythm
/// and a readable maximum width on iPad, Mac and large foldable screens.
struct StudyModeContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large, content: content)
                .frame(maxWidth: ContentWidth.reading)
                .frame(maxWidth: .infinity)
                .scenePadding(.horizontal)
                .padding(.vertical, Spacing.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.screenBackground)
    }
}
