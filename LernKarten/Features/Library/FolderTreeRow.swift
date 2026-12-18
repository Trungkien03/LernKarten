import SwiftUI

/// A folder that expands to show its subfolders and study sets (or pages), recursively.
/// Items of the same kind and folders can be dropped onto it.
struct FolderTreeRow: View {
    let folder: StudyFolder
    let actions: LibraryActions

    #if DEBUG
    @State private var isExpanded = ScreenshotDemoData.isShowing(.library)
    #else
    @State private var isExpanded = false
    #endif
    @State private var isDropTargeted = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(folder.sortedSubfolders) { subfolder in
                FolderTreeRow(folder: subfolder, actions: actions)
            }
            if isPageFolder {
                ForEach(folder.sortedPages) { page in
                    PageTreeRow(page: page, actions: actions)
                }
            } else {
                ForEach(folder.sortedStudySets) { studySet in
                    LibraryStudySetRow(studySet: studySet, actions: actions)
                }
            }
            if folder.isEmpty {
                Text(isPageFolder ? "Thư mục trống — kéo trang vào đây" : "Thư mục trống — kéo học phần vào đây")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } label: {
            folderLabel
        }
    }

    private var isPageFolder: Bool { folder.contentKind == .pages }

    private var folderLabel: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: isDropTargeted ? "folder.fill.badge.plus" : "folder.fill")
                .foregroundStyle(.tint)
                .symbolEffect(.bounce, value: isDropTargeted)
                .frame(width: 24)
            Text(folder.name)
                .lineLimit(1)
            Spacer(minLength: Spacing.xSmall)
            // Counted once per render: the count walks every subfolder.
            let itemCount = folder.totalItemCount
            Text("\(itemCount)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel(isPageFolder ? String(localized: "\(itemCount) trang", bundle: .appLanguage) : String(localized: "\(itemCount) học phần", bundle: .appLanguage))
        }
        .padding(.vertical, Spacing.xxSmall)
        .contentShape(Rectangle())
        // Tapping anywhere on the row opens or closes the folder, not only the chevron.
        .onTapGesture {
            withMotionAwareAnimation { isExpanded.toggle() }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isExpanded ? String(localized: "Thu gọn thư mục", bundle: .appLanguage) : String(localized: "Mở thư mục", bundle: .appLanguage))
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
            let didMove = actions.dropItems(droppedItems, .folder(folder))
            if didMove { withMotionAwareAnimation { isExpanded = true } }
            return didMove
        } isTargeted: { isTargeted in
            isDropTargeted = isTargeted
        }
        // Swipe left: delete / rename / move. Swipe right: new subfolder.
        .swipeActions(edge: .trailing) {
            Button("Xóa", systemImage: "trash", role: .destructive) { actions.deleteFolder(folder) }
            Button("Đổi tên", systemImage: "pencil") { actions.renameFolder(folder) }
                .tint(.orange)
            Button("Di chuyển", systemImage: "folder") { actions.moveFolder(folder) }
                .tint(.indigo)
        }
        .swipeActions(edge: .leading) {
            Button("Thư mục con mới", systemImage: "folder.badge.plus") { actions.createFolder(folder) }
                .tint(.teal)
        }
        .contextMenu {
            if isPageFolder {
                Button("Trang mới ở đây", systemImage: "doc.badge.plus") { actions.createPage(.folder(folder)) }
            } else {
                Button("Học phần mới ở đây", systemImage: "square.and.pencil") { actions.createStudySet(folder) }
                Button("Nhập vào thư mục này", systemImage: "square.and.arrow.down") { actions.importStudySet(folder) }
            }
            Button("Thư mục con mới", systemImage: "folder.badge.plus") { actions.createFolder(folder) }
            Divider()
            Button("Đổi tên", systemImage: "pencil") { actions.renameFolder(folder) }
            Button("Di chuyển tới…", systemImage: "folder") { actions.moveFolder(folder) }
            Divider()
            Button("Xóa thư mục", systemImage: "trash", role: .destructive) { actions.deleteFolder(folder) }
        }
    }
}
