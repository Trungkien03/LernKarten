import SwiftUI

/// Creates a new card or edits an existing one.
struct CardEditorSheet: View {
    let studySet: StudySet
    /// `nil` creates a new card.
    let card: Flashcard?

    @Environment(\.dismiss) private var dismiss
    @State private var term = ""
    @State private var definition = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Thuật ngữ") {
                    TextField("VD: der Mann, die Männer", text: $term, axis: .vertical)
                }
                Section {
                    TextField("VD: người đàn ông — VD: Der Mann liest.", text: $definition, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text("Định nghĩa")
                } footer: {
                    Text("Thêm \"— VD: …\" để kèm câu ví dụ.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle(card == nil ? String(localized: "Thêm thẻ", bundle: .appLanguage) : String(localized: "Sửa thẻ", bundle: .appLanguage))
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu", action: save)
                        .disabled(term.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                term = card?.term ?? ""
                definition = card?.definition ?? ""
            }
        }
        .macSheetFrame(minWidth: 460, minHeight: 360)
    }

    private func save() {
        let trimmedTerm = term.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDefinition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        if let card {
            card.term = trimmedTerm
            card.definition = trimmedDefinition
        } else {
            let newCard = Flashcard(
                term: trimmedTerm,
                definition: trimmedDefinition,
                position: studySet.nextCardPosition
            )
            newCard.studySet = studySet
        }
        studySet.markAsUpdated()
        dismiss()
    }
}
