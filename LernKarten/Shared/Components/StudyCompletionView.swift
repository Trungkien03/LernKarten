import SwiftUI

/// End-of-session screen shared by the study modes.
struct StudyCompletionView<Actions: View>: View {
    let systemImage: String
    let title: String
    let message: String
    @ViewBuilder let actions: () -> Actions

    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionEnabled

    var body: some View {
        VStack(spacing: Spacing.large) {
            Image(systemName: systemImage)
                .font(.system(size: 64))
                .foregroundStyle(.tint)
                .symbolRenderingMode(.hierarchical)
                .symbolEffect(.bounce, value: hasAppeared)
                .accessibilityHidden(true)
            VStack(spacing: Spacing.xSmall) {
                Text(title)
                    .font(.title.bold())
                Text(message)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            VStack(spacing: Spacing.small, content: actions)
                .controlSize(.large)
                .frame(maxWidth: 320)
        }
        .padding(Spacing.xxLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .scaleEffect(hasAppeared || isReduceMotionEnabled ? 1 : 0.94)
        .opacity(hasAppeared ? 1 : 0)
        .onAppear {
            withAnimation(AppAnimation.standard) { hasAppeared = true }
        }
    }
}
