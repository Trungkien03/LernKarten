import SwiftUI

/// A study set in the library tree: opens on tap, can be dragged into folders.
struct LibraryStudySetRow: View {
    let studySet: StudySet
    let actions: LibraryActions

    var body: some View {
        NavigationLink(value: studySet) {
            StudySetRow(studySet: studySet)
        }
        .draggable(LibraryItemTransfer(studySet)) {
            Label(studySet.title, systemImage: "rectangle.stack")
                .padding(Spacing.xSmall)
        }
        .contextMenu {
            Button("Di chuyển tới thư mục…", systemImage: "folder") {
                actions.moveStudySet(studySet)
            }
            Divider()
            Button("Xóa học phần", systemImage: "trash", role: .destructive) {
                actions.deleteStudySet(studySet)
            }
        }
    }
}
