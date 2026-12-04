import SwiftUI

/// A horizontal bar with coloured segments, e.g. mastered (green) + learning (orange).
struct StudyProgressBar: View {
    struct Segment: Identifiable {
        let id = UUID()
        let value: Int
        let color: Color
    }

    let segments: [Segment]
    let total: Int

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                HStack(spacing: 0) {
                    ForEach(segments) { segment in
                        Rectangle()
                            .fill(segment.color)
                            .frame(width: segmentWidth(segment.value, fullWidth: geometry.size.width))
                    }
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: 8)
        .motionAwareAnimation(AppAnimation.progress, value: segments.map(\.value))
        .accessibilityElement()
        .accessibilityValue("\(segments.map(\.value).reduce(0, +)) / \(total)")
    }

    private func segmentWidth(_ value: Int, fullWidth: CGFloat) -> CGFloat {
        guard total > 0 else { return 0 }
        return fullWidth * CGFloat(value) / CGFloat(total)
    }
}
