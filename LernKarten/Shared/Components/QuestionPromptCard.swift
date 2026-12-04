import SwiftUI

/// The prompt area shown at the top of every Learn / Write / Test question.
struct QuestionPromptCard: View {
    let label: String
    let prompt: String
    var speakableText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.xSmall) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: Spacing.xSmall)
                if let speakableText {
                    SpeakButton(text: speakableText)
                }
            }
            Text(prompt)
                .font(.title2.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(Spacing.large)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
    }
}
