import SwiftUI

struct StudySetRow: View {
    let studySet: StudySet

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(studySet.title)
                .font(.headline)
                .lineLimit(2)
            HStack(spacing: Spacing.xSmall) {
                HStack(spacing: Spacing.xxSmall) {
                    Image(systemName: "rectangle.stack")
                    Text("\(studySet.cardList.count) thẻ")
                }
                Text("·")
                Text("Thuộc \(Int(studySet.masteryProgress * 100))%")
                    .contentTransition(.numericText())
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            ProgressView(value: studySet.masteryProgress)
                .tint(.green)
        }
        .padding(.vertical, Spacing.xxSmall)
    }
}
