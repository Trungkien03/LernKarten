import SwiftData
import SwiftUI

/// Creates a folder (optionally inside another one) or renames an existing folder.
struct FolderEditorSheet: View {
    /// `nil` creates a new folder.
    let folder: StudyFolder?
    let parentFolder: StudyFolder?
    /// The kind of a new top-level folder; subfolders take their parent's kind.
    var kind: FolderContentKind = .studySets

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("folder.name", text: $name)
                        .focused($isNameFocused)
                        .onSubmit(save)
                } footer: {
                    if let parentFolder, folder == nil {
                        Label("folder.location \(parentFolder.path)", systemImage: "folder")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(folder == nil ? String(localized: "library.newFolder", bundle: .appLanguage) : String(localized: "folder.rename.title", bundle: .appLanguage))
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(folder == nil ? String(localized: "common.create", bundle: .appLanguage) : String(localized: "common.save", bundle: .appLanguage), action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                name = folder?.name ?? ""
                isNameFocused = true
            }
        }
        .macSheetFrame(minWidth: 400, minHeight: 200)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        if let folder {
            folder.name = trimmedName
            folder.markAsUpdated()
        } else {
            LibraryOrganizer.createFolder(named: trimmedName, in: parentFolder, kind: kind, context: modelContext)
        }
        dismiss()
    }
}
