import SwiftData
import SwiftUI

/// Where selected cards should be moved or copied: any other study set, or a new one.
struct CardDestinationSheet: View {
    enum Operation {
        case move
        case copy
    }

    let operation: Operation
    let cardCount: Int
    /// `nil` when the cards come from several sets (the Review list).
    let sourceStudySet: StudySet?
    let onSelect: (StudySet) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudySet.title) private var allStudySets: [StudySet]
    @State private var newStudySetTitle = ""
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Spacing.small) {
                        Image(systemName: "plus.rectangle.on.rectangle")
                            .foregroundStyle(.tint)
                            .frame(width: 24)
                        TextField("cardDestination.newSet.name", text: $newStudySetTitle)
                            .onSubmit(createAndSelect)
                        Button("common.create", action: createAndSelect)
                            .buttonStyle(.borderless)
                            .disabled(newStudySetTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .frame(minHeight: HitTarget.minimum)
                } header: {
                    Text("library.newStudySet")
                } footer: {
                    if let folder = sourceStudySet?.folder {
                        Text("cardDestination.newSet.footer \(folder.path)")
                    }
                }

                Section {
                    ForEach(destinationStudySets) { studySet in
                        Button {
                            choose(studySet)
                        } label: {
                            destinationRow(for: studySet)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("library.existingStudySets")
                }
            }
            .searchable(text: $searchText, prompt: String(localized: "cardDestination.search.prompt", bundle: .appLanguage))
            .navigationTitle(title)
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
            }
        }
        .macSheetFrame(minWidth: 460, minHeight: 520)
    }

    private var title: String {
        switch operation {
        case .move: String(localized: "cardDestination.title.move \(cardCount)", bundle: .appLanguage)
        case .copy: String(localized: "cardDestination.title.copy \(cardCount)", bundle: .appLanguage)
        }
    }

    /// Moving into the same set does nothing, so it is left out; copying into it duplicates the cards.
    private var destinationStudySets: [StudySet] {
        let trimmedQuery = searchText.trimmingCharacters(in: .whitespaces)
        return allStudySets
            .filter { operation == .copy || $0 !== sourceStudySet }
            .filter { trimmedQuery.isEmpty || $0.title.localizedCaseInsensitiveContains(trimmedQuery) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private func destinationRow(for studySet: StudySet) -> some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: "rectangle.stack")
                .foregroundStyle(.tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                Text(studySet.title)
                    .foregroundStyle(.primary)
                if let folder = studySet.folder {
                    Text(folder.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: Spacing.xSmall)
            Text("\(studySet.cardList.count)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: HitTarget.minimum)
        .contentShape(Rectangle())
    }

    private func createAndSelect() {
        guard !newStudySetTitle.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let newStudySet = LibraryOrganizer.createStudySet(named: newStudySetTitle, in: sourceStudySet?.folder, context: modelContext)
        choose(newStudySet)
    }

    private func choose(_ studySet: StudySet) {
        onSelect(studySet)
        dismiss()
    }
}
