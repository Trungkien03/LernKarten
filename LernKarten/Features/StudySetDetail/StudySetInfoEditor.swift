import SwiftData
import SwiftUI

/// Creates a new (empty) study set or renames an existing one.
struct StudySetInfoEditor: View {
    /// `nil` creates a new study set.
    let studySet: StudySet?
    /// Folder a newly created set goes into.
    var folder: StudyFolder? = nil
    var onSave: (StudySet) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title = ""
    @State private var summary = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("studySetEditor.name", text: $title)
                TextField("studySetEditor.description", text: $summary, axis: .vertical)
                    .lineLimit(2...5)
            }
            .formStyle(.grouped)
            .navigationTitle(studySet == nil ? String(localized: "library.newStudySet", bundle: .appLanguage) : String(localized: "studySetEditor.title.edit", bundle: .appLanguage))
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.save", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                title = studySet?.title ?? ""
                summary = studySet?.summary ?? ""
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 260)
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedSet: StudySet
        if let studySet {
            studySet.title = trimmedTitle
            studySet.summary = trimmedSummary
            studySet.markAsUpdated()
            savedSet = studySet
        } else {
            savedSet = StudySet(title: trimmedTitle, summary: trimmedSummary)
            modelContext.insert(savedSet)
            LibraryOrganizer.move(savedSet, to: folder)
        }
        onSave(savedSet)
        dismiss()
    }
}
