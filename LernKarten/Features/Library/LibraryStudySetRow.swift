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
            Button("Xóa", systemImage: "trash", role: .destructive) {
                actions.deleteStudySet(studySet)
            }
            Button("Di chuyển", systemImage: "folder") {
                actions.moveStudySet(studySet)
            }
            .tint(.indigo)
        }
        .swipeActions(edge: .leading) {
            Button("Nhân bản", systemImage: "plus.square.on.square") {
                actions.duplicateStudySet(studySet)
            }
            .tint(.teal)
        }
        .contextMenu {
            Button("Di chuyển tới thư mục…", systemImage: "folder") {
                actions.moveStudySet(studySet)
            }
            Button("Nhân bản học phần", systemImage: "plus.square.on.square") {
                actions.duplicateStudySet(studySet)
            }
            Divider()
            Button("Xóa học phần", systemImage: "trash", role: .destructive) {
                actions.deleteStudySet(studySet)
            }
        }
    }
}
