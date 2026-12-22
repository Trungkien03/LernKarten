import SwiftData
import SwiftUI

/// Links a page to a study set (e.g. the grammar notes of a lesson to its vocabulary), or removes the link.
struct StudySetLinkSheet: View {
    @Bindable var page: NotePage
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \StudySet.title) private var studySets: [StudySet]
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                if page.linkedStudySet != nil {
                    Button("studySetLink.action.unlink", systemImage: "link.badge.plus", role: .destructive) {
                        page.linkedStudySet = nil
                        dismiss()
                    }
                }
                ForEach(filteredSets) { studySet in
                    Button {
                        page.linkedStudySet = studySet
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                                Text(studySet.title).foregroundStyle(.primary)
                                if let path = studySet.folder?.path {
                                    Text(path).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if page.linkedStudySet === studySet {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .searchable(text: $searchText)
            .navigationTitle("studySetLink.title")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 480)
    }

    private var filteredSets: [StudySet] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return studySets }
        return studySets.filter { $0.title.localizedStandardContains(query) }
    }
}
