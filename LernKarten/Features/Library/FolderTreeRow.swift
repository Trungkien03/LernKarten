import SwiftUI

/// A folder that expands to show its subfolders and study sets, recursively.
/// Study sets and folders can be dropped onto it.
struct FolderTreeRow: View {
    let folder: StudyFolder
    let actions: LibraryActions

    @State private var isExpanded = false
    @State private var isDropTargeted = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(folder.sortedSubfolders) { subfolder in
                FolderTreeRow(folder: subfolder, actions: actions)
            }
            ForEach(folder.sortedStudySets) { studySet in
                LibraryStudySetRow(studySet: studySet, actions: actions)
            }
            if folder.subfolderList.isEmpty && folder.studySetList.isEmpty {
                Text("Thư mục trống — kéo học phần vào đây")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } label: {
            folderLabel
        }
    }

    private var folderLabel: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: isDropTargeted ? "folder.fill.badge.plus" : "folder.fill")
                .foregroundStyle(.tint)
                .symbolEffect(.bounce, value: isDropTargeted)
                .frame(width: 24)
            Text(folder.name)
                .lineLimit(1)
            Spacer(minLength: Spacing.xSmall)
            Text("\(folder.totalStudySetCount)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel("\(folder.totalStudySetCount) học phần")
        }
        .padding(.vertical, Spacing.xxSmall)
        .contentShape(Rectangle())
        // Tapping anywhere on the row opens or closes the folder, not only the chevron.
        .onTapGesture {
            withMotionAwareAnimation { isExpanded.toggle() }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isExpanded ? String(localized: "Thu gọn thư mục") : String(localized: "Mở thư mục"))
        .background(
            RoundedRectangle(cornerRadius: CornerRadius.small)
                .fill(Color.accentColor.opacity(isDropTargeted ? 0.15 : 0))
                .padding(-Spacing.xxSmall)
        )
        .motionAwareAnimation(AppAnimation.quick, value: isDropTargeted)
        .draggable(LibraryItemTransfer(folder)) {
            Label(folder.name, systemImage: "folder.fill")
                .padding(Spacing.xSmall)
        }
        .dropDestination(for: LibraryItemTransfer.self) { droppedItems, _ in
            let didMove = actions.dropItems(droppedItems, folder)
            if didMove { withMotionAwareAnimation { isExpanded = true } }
            return didMove
        } isTargeted: { isTargeted in
            isDropTargeted = isTargeted
        }
        .contextMenu {
            Button("Học phần mới ở đây", systemImage: "square.and.pencil") { actions.createStudySet(folder) }
            Button("Nhập vào thư mục này", systemImage: "square.and.arrow.down") { actions.importStudySet(folder) }
            Button("Thư mục con mới", systemImage: "folder.badge.plus") { actions.createFolder(folder) }
            Divider()
            Button("Đổi tên", systemImage: "pencil") { actions.renameFolder(folder) }
            Button("Di chuyển tới…", systemImage: "folder") { actions.moveFolder(folder) }
            Divider()
            Button("Xóa thư mục", systemImage: "trash", role: .destructive) { actions.deleteFolder(folder) }
        }
    }
}
