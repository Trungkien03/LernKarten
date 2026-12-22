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
                Text(isPageFolder ? "folder.empty.pages" : "folder.empty.studySets")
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
                .accessibilityLabel(isPageFolder ? String(localized: "folder.pageCount \(itemCount)", bundle: .appLanguage) : String(localized: "folder.studySetCount \(itemCount)", bundle: .appLanguage))
        }
        .padding(.vertical, Spacing.xxSmall)
        .contentShape(Rectangle())
        // Tapping anywhere on the row opens or closes the folder, not only the chevron.
        .onTapGesture {
            withMotionAwareAnimation { isExpanded.toggle() }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isExpanded ? String(localized: "folder.accessibility.collapse", bundle: .appLanguage) : String(localized: "folder.accessibility.expand", bundle: .appLanguage))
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
            Button("common.delete", systemImage: "trash", role: .destructive) { actions.deleteFolder(folder) }
            Button("common.rename", systemImage: "pencil") { actions.renameFolder(folder) }
                .tint(.orange)
            Button("common.move", systemImage: "folder") { actions.moveFolder(folder) }
                .tint(.indigo)
        }
        .swipeActions(edge: .leading) {
            Button("folder.action.newSubfolder", systemImage: "folder.badge.plus") { actions.createFolder(folder) }
                .tint(.teal)
        }
        .contextMenu {
            if isPageFolder {
                Button("folder.action.newPage", systemImage: "doc.badge.plus") { actions.createPage(.folder(folder)) }
            } else {
                Button("folder.action.newStudySet", systemImage: "square.and.pencil") { actions.createStudySet(folder) }
                Button("folder.action.import", systemImage: "square.and.arrow.down") { actions.importStudySet(folder) }
            }
            Button("folder.action.newSubfolder", systemImage: "folder.badge.plus") { actions.createFolder(folder) }
            Divider()
            Button("common.rename", systemImage: "pencil") { actions.renameFolder(folder) }
            Button("common.moveTo", systemImage: "folder") { actions.moveFolder(folder) }
            Divider()
            Button("folder.action.delete", systemImage: "trash", role: .destructive) { actions.deleteFolder(folder) }
        }
    }
}
