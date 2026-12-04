import SwiftUI

struct MatchTileView: View {
    enum DisplayState: Equatable {
        case normal
        case selected
        case mismatched
        case matched
    }

    let tile: MatchTile
    let displayState: DisplayState
    let shakeCount: Int
    let action: () -> Void

    /// Grows with Dynamic Type so long words stay readable.
    @ScaledMetric(relativeTo: .body) private var minimumTileHeight: CGFloat = 96

    var body: some View {
        Button(action: action) {
            Text(tile.text)
                .font(tile.isTerm ? .body.weight(.semibold) : .callout)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .padding(Spacing.small)
                .frame(maxWidth: .infinity, minHeight: minimumTileHeight)
                .background(backgroundColor, in: RoundedRectangle(cornerRadius: CornerRadius.large))
                .overlay(
                    RoundedRectangle(cornerRadius: CornerRadius.large)
                        .strokeBorder(borderColor, lineWidth: displayState == .normal ? 1 : 2)
                )
                .contentShape(RoundedRectangle(cornerRadius: CornerRadius.large))
        }
        .buttonStyle(.pressable)
        .scaleEffect(displayState == .selected ? 1.03 : (displayState == .matched ? 0.6 : 1))
        .opacity(displayState == .matched ? 0 : 1)
        .shake(times: displayState == .mismatched ? shakeCount : 0)
        .motionAwareAnimation(AppAnimation.standard, value: displayState)
        .disabled(displayState == .matched)
        .accessibilityAddTraits(displayState == .selected ? .isSelected : [])
    }

    private var backgroundColor: Color {
        switch displayState {
        case .selected: .accentColor.opacity(0.15)
        case .mismatched: .red.opacity(0.15)
        case .normal, .matched: .cardBackground
        }
    }

    private var borderColor: Color {
        switch displayState {
        case .selected: .accentColor
        case .mismatched: .red
        case .normal, .matched: .secondary.opacity(0.2)
        }
    }
}
