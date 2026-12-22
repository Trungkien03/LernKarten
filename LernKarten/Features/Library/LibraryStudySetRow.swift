import SwiftUI

/// A study set in the library tree: opens on tap, can be dragged into folders.
struct LibraryStudySetRow: View {
    let studySet: StudySet
    let actions: LibraryActions

    var body: some View {
        NavigationLink(value: SidebarItem.studySet(studySet)) {
            StudySetRow(studySet: studySet)
        }
        .draggable(LibraryItemTransfer(studySet)) {
            Label(studySet.title, systemImage: "rectangle.stack")
                .padding(Spacing.xSmall)
        }
        // Swipe left: delete / move. Swipe right: duplicate.
        .swipeActions(edge: .trailing) {
            Button("common.delete", systemImage: "trash", role: .destructive) {
                actions.deleteStudySet(studySet)
            }
            Button("common.move", systemImage: "folder") {
                actions.moveStudySet(studySet)
            }
            .tint(.indigo)
        }
        .swipeActions(edge: .leading) {
            Button("common.duplicate", systemImage: "plus.square.on.square") {
                actions.duplicateStudySet(studySet)
            }
            .tint(.teal)
        }
        .contextMenu {
            Button("studySet.action.moveToFolder", systemImage: "folder") {
                actions.moveStudySet(studySet)
            }
            Button("studySet.action.duplicate", systemImage: "plus.square.on.square") {
                actions.duplicateStudySet(studySet)
            }
            Divider()
            Button("studySet.action.delete", systemImage: "trash", role: .destructive) {
                actions.deleteStudySet(studySet)
            }
        }
    }
}
