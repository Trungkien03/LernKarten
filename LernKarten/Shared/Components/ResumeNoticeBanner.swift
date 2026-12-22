import SwiftUI

/// Small banner shown when a study mode continues an unfinished session,
/// with a button to start over instead.
struct ResumeNoticeBanner: View {
    let message: String
    let onStartOver: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: "arrow.uturn.forward.circle.fill")
                .font(.title3)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("study.action.restart", action: onStartOver)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderless)
            Button("common.close", systemImage: "xmark", action: onDismiss)
                .labelStyle(.iconOnly)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: CornerRadius.medium))
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
