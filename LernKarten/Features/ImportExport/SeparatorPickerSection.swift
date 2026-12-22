import SwiftUI

/// Quizlet-style separator options, shared by import and export.
struct SeparatorPickerSection: View {
    @Binding var separators: CardSeparators
    let termTitle: String
    let cardTitle: String

    var body: some View {
        Section {
            Picker(termTitle, selection: $separators.termOption) {
                ForEach(TermSeparatorOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            if separators.termOption == .custom {
                TextField("import.separator.customTerm", text: $separators.customTermSeparator)
                    .answerInputStyle()
            }

            Picker(cardTitle, selection: $separators.cardOption) {
                ForEach(CardSeparatorOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            if separators.cardOption == .custom {
                TextField("import.separator.customCard", text: $separators.customCardSeparator)
                    .answerInputStyle()
            }
        }
    }
}
