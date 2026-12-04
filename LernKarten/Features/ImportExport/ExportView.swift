import SwiftUI

/// Shows the set as Quizlet-compatible text that can be copied, shared or saved.
struct ExportView: View {
    let studySet: StudySet

    @Environment(\.dismiss) private var dismiss
    @State private var separators = CardSeparators.quizletDefault
    @State private var isShowingFileExporter = false
    @State private var didCopy = false

    var body: some View {
        let exportedText = CardTextExporter.exportText(for: studySet.orderedCards, separators: separators)

        NavigationStack {
            Form {
                SeparatorPickerSection(
                    separators: $separators,
                    termTitle: String(localized: "Giữa thuật ngữ và định nghĩa", bundle: .appLanguage),
                    cardTitle: String(localized: "Giữa các thẻ", bundle: .appLanguage)
                )

                Section {
                    ScrollView {
                        Text(exportedText)
                            .font(.system(.callout, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(minHeight: 200, maxHeight: 320)
                } header: {
                    Text("\(studySet.cardList.count) thẻ")
                }

                Section {
                    Button(didCopy ? String(localized: "Đã sao chép!", bundle: .appLanguage) : String(localized: "Sao chép văn bản", bundle: .appLanguage), systemImage: didCopy ? "checkmark" : "doc.on.doc") {
                        Clipboard.copy(exportedText)
                        withMotionAwareAnimation { didCopy = true }
                    }
                    ShareLink(item: exportedText) {
                        Label("Chia sẻ…", systemImage: "square.and.arrow.up")
                    }
                    Button("Lưu thành tệp…", systemImage: "square.and.arrow.down.on.square") {
                        isShowingFileExporter = true
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Xuất học phần")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
            .onChange(of: separators) { didCopy = false }
            .hapticFeedback(.success, trigger: didCopy)
            .fileExporter(
                isPresented: $isShowingFileExporter,
                document: PlainTextDocument(text: exportedText),
                contentType: .plainText,
                defaultFilename: CardTextExporter.suggestedFileName(for: studySet.title)
            ) { _ in }
        }
        .macSheetFrame(minWidth: 600, minHeight: 600)
    }
}
