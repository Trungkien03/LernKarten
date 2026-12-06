import SwiftUI

/// Creates a new card or edits an existing one.
/// When adding, "Lưu & thêm tiếp" keeps the sheet open for typing many cards in a row.
struct CardEditorSheet: View {
    let studySet: StudySet
    /// `nil` creates a new card.
    let card: Flashcard?

    @Environment(\.dismiss) private var dismiss
    @State private var term = ""
    @State private var definition = ""
    @State private var addedCardCount = 0
    @State private var hapticTrigger = HapticTrigger()
    @FocusState private var focusedField: Field?

    private enum Field {
        case term
        case definition
    }

    private var canSave: Bool {
        !term.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Thuật ngữ") {
                    TextField("VD: der Mann, die Männer", text: $term, axis: .vertical)
                        .focused($focusedField, equals: .term)
                }
                Section {
                    TextField("VD: người đàn ông — VD: Der Mann liest.", text: $definition, axis: .vertical)
                        .lineLimit(2...6)
                        .focused($focusedField, equals: .definition)
                } header: {
                    Text("Định nghĩa")
                } footer: {
                    Text("Thêm \"— VD: …\" để kèm câu ví dụ.")
                }
                if card == nil {
                    Section {
                        Button {
                            saveAndContinue()
                        } label: {
                            Label("Lưu & thêm tiếp", systemImage: "plus.rectangle.on.rectangle")
                                .frame(maxWidth: .infinity)
                        }
                        .disabled(!canSave)
                        .keyboardShortcut(.return, modifiers: [.command, .shift])
                    } footer: {
                        if addedCardCount > 0 {
                            Text("Đã thêm \(addedCardCount) thẻ vào \"\(studySet.title)\".")
                                .contentTransition(.numericText())
                        } else {
                            Text("Thêm nhiều thẻ liên tiếp mà không cần đóng cửa sổ. Muốn thêm hàng loạt, dùng Nhập từ văn bản.")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(card == nil ? String(localized: "Thêm thẻ", bundle: .appLanguage) : String(localized: "Sửa thẻ", bundle: .appLanguage))
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if addedCardCount > 0 {
                        Button("Xong") { dismiss() }
                    } else {
                        Button("Hủy") { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu", action: save)
                        .disabled(!canSave)
                }
            }
            .onAppear {
                term = card?.term ?? ""
                definition = card?.definition ?? ""
                if card == nil { focusedField = .term }
            }
        }
        .hapticFeedback(hapticTrigger)
        .macSheetFrame(minWidth: 460, minHeight: 360)
    }

    private func save() {
        guard canSave else { return }
        writeCard()
        dismiss()
    }

    private func saveAndContinue() {
        guard canSave else { return }
        writeCard()
        addedCardCount += 1
        term = ""
        definition = ""
        focusedField = .term
        hapticTrigger.fire(.success)
    }

    private func writeCard() {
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
    }
}
