import SwiftUI

struct TestResultHeader: View {
    let result: TestResult
    let onRetake: () -> Void
    let onChangeSettings: () -> Void

    @State private var animatedProgress = 0.0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xLarge) {
                scoreRing
                summary
                Spacer(minLength: 0)
            }
            VStack(spacing: Spacing.medium) {
                scoreRing
                summary
            }
        }
        .padding(Spacing.large)
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
        .onAppear {
            withMotionAwareAnimation(.easeOut(duration: 0.8)) {
                animatedProgress = Double(result.percent) / 100
            }
        }
    }

    private var scoreRing: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 10)
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(scoreColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(result.percent)%")
                .font(.title2.bold().monospacedDigit())
        }
        .frame(width: 96, height: 96)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("test.result.accessibilityScore \(result.percent)")
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(headline).font(.title3.bold())
            Text("test.result.correctAndWrong \(result.correctCount) \(result.totalCount - result.correctCount)")
                .foregroundStyle(.secondary)
            HStack(spacing: Spacing.small) {
                Button("test.result.newTest", action: onRetake)
                    .buttonStyle(.borderedProminent)
                Button("test.result.changeOptions", action: onChangeSettings)
                    .buttonStyle(.bordered)
            }
            .padding(.top, Spacing.xxSmall)
        }
    }

    private var scoreColor: Color {
        switch result.percent {
        case 80...: .green
        case 50..<80: .orange
        default: .red
        }
    }

    private var headline: String {
        switch result.percent {
        case 90...: String(localized: "test.result.excellent", bundle: .appLanguage)
        case 70..<90: String(localized: "test.result.good", bundle: .appLanguage)
        case 50..<70: String(localized: "test.result.fair", bundle: .appLanguage)
        default: String(localized: "test.result.keepPracticing", bundle: .appLanguage)
        }
    }
}
