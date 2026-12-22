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
                    termTitle: String(localized: "import.separator.betweenTermAndDefinition", bundle: .appLanguage),
                    cardTitle: String(localized: "import.separator.betweenCards", bundle: .appLanguage)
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
                    Text("common.cardCount \(studySet.cardList.count)")
                }

                Section {
                    Button(didCopy ? String(localized: "export.copied", bundle: .appLanguage) : String(localized: "export.action.copyText", bundle: .appLanguage), systemImage: didCopy ? "checkmark" : "doc.on.doc") {
                        Clipboard.copy(exportedText)
                        withMotionAwareAnimation { didCopy = true }
                    }
                    ShareLink(item: exportedText) {
                        Label("export.action.share", systemImage: "square.and.arrow.up")
                    }
                    Button("export.action.saveAsFile", systemImage: "square.and.arrow.down.on.square") {
                        isShowingFileExporter = true
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("export.title")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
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
