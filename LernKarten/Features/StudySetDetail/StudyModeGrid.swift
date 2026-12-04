import SwiftUI

struct StudyModeGrid: View {
    let onSelect: (StudyMode) -> Void

    /// Tiles grow with Dynamic Type so labels never truncate.
    @ScaledMetric(relativeTo: .headline) private var minimumTileWidth: CGFloat = 150

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: minimumTileWidth), spacing: Spacing.small)],
            spacing: Spacing.small
        ) {
            ForEach(StudyMode.allCases) { mode in
                Button {
                    onSelect(mode)
                } label: {
                    StudyModeTile(mode: mode)
                }
                .buttonStyle(.pressable)
                .iPadPointerLiftEffect()
            }
        }
    }
}

private struct StudyModeTile: View {
    let mode: StudyMode

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Image(systemName: mode.systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(mode.tintColor.gradient, in: RoundedRectangle(cornerRadius: CornerRadius.small + 2))
                .padding(.bottom, Spacing.xxSmall)
                .accessibilityHidden(true)
            Text(mode.title)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(mode.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
        .contentShape(RoundedRectangle(cornerRadius: CornerRadius.large))
    }
}
