import SwiftData
import SwiftUI

/// The page library: page folders and pages (with sub-pages) in a tree, with the same folder handling
/// as the flashcard library — nested folders, move, rename, delete, drag and drop, and selecting several items.
struct PagesLibraryView: View {
    @Binding var selection: SidebarItem?

    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<StudyFolder> { $0.parent == nil && $0.contentKindRawValue == "pages" }) private var rootFolders: [StudyFolder]
    @Query(filter: #Predicate<StudyFolder> { $0.contentKindRawValue == "pages" }) private var allFolders: [StudyFolder]
    @Query(filter: #Predicate<NotePage> { $0.folder == nil && $0.parentPage == nil }, sort: \NotePage.updatedAt, order: .reverse)
    private var rootPages: [NotePage]
    @Query(sort: \NotePage.title) private var allPages: [NotePage]

    @State private var activeSheet: PagesSheet?
    @State private var pagePendingDeletion: NotePage?
    @State private var folderPendingDeletion: StudyFolder?
    @State private var moveErrorMessage: String?
    @State private var hapticTrigger = HapticTrigger()
    @State private var isSelecting = false
    @State private var selectedItemIDs: Set<PersistentIdentifier> = []
    @State private var isShowingDeleteSelectionConfirmation = false
    @State private var searchText = ""

    var body: some View {
        List(selection: $selection) {
            if isSelecting {
                selectionSections
            } else if !trimmedSearchText.isEmpty {
                searchResults
            } else {
                librarySections
            }
        }
        .navigationTitle("Trang")
        .searchable(text: $searchText, prompt: Text("Tìm trong trang"))
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                LibrarySelectionBar(
                    selectedCount: selectedItemIDs.count,
                    hint: String(localized: "Chạm để chọn thư mục hoặc trang", bundle: .appLanguage),
                    onMove: { activeSheet = .moveSelection },
                    onDelete: { isShowingDeleteSelectionConfirmation = true }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .motionAwareAnimation(AppAnimation.standard, value: isSelecting)
        .confirmationDialog(
            String(localized: "Xóa \(selectedItemIDs.count) mục đã chọn?", bundle: .appLanguage),
            isPresented: $isShowingDeleteSelectionConfirmation,
            titleVisibility: .visible
        ) {
            Button("Xóa", role: .destructive, action: deleteSelection)
        } message: {
            Text("Trang đã chọn và các trang con của nó bị xóa vĩnh viễn. Với thư mục đã chọn, chỉ thư mục bị xóa; nội dung còn lại được chuyển ra ngoài.")
        }
        .dropDestination(for: LibraryItemTransfer.self) { droppedItems, _ in
            handleDrop(droppedItems, into: .top)
        }
        .overlay {
            if rootFolders.isEmpty && rootPages.isEmpty && !isSelecting {
                emptyView
            }
        }
        .toolbar { toolbarContent }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(for: sheet)
        }
        .confirmationDialog(
            String(localized: "Xóa trang này?", bundle: .appLanguage),
            isPresented: isPresenting($pagePendingDeletion),
            titleVisibility: .visible,
            presenting: pagePendingDeletion
        ) { page in
            Button("Xóa \"\(page.displayTitle)\"", role: .destructive) { delete(page) }
        } message: { page in
            let subpageCount = page.allPages.count - 1
            if subpageCount > 0 {
                Text("Trang này và \(subpageCount) trang con sẽ bị xóa vĩnh viễn.")
            } else {
                Text("Trang này sẽ bị xóa vĩnh viễn.")
            }
        }
        .confirmationDialog(
            String(localized: "Xóa thư mục này?", bundle: .appLanguage),
            isPresented: isPresenting($folderPendingDeletion),
            titleVisibility: .visible,
            presenting: folderPendingDeletion
        ) { folder in
            Button("Xóa thư mục \"\(folder.name)\"", role: .destructive) { delete(folder) }
        } message: { folder in
            Text("Chỉ xóa thư mục. \(folder.totalPageCount) trang và các thư mục con bên trong sẽ được chuyển ra \(folder.parent?.name ?? String(localized: "Trang", bundle: .appLanguage)).")
        }
        .alert("Không thể di chuyển", isPresented: isPresenting($moveErrorMessage)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(moveErrorMessage ?? "")
        }
        .hapticFeedback(hapticTrigger)
    }

    // MARK: - Sections

    @ViewBuilder
    private var librarySections: some View {
        if !sortedRootFolders.isEmpty {
            Section("Thư mục") {
                ForEach(sortedRootFolders) { folder in
                    FolderTreeRow(folder: folder, actions: actions)
                }
            }
        }
        if !rootPages.isEmpty {
            Section("Trang") {
                ForEach(rootPages) { page in
                    PageTreeRow(page: page, actions: actions)
                }
            }
        }
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @ViewBuilder
    private var searchResults: some View {
        let matches = allPages.filter {
            $0.title.localizedStandardContains(trimmedSearchText) || $0.searchText.localizedStandardContains(trimmedSearchText)
        }
        if matches.isEmpty {
            Text("Không tìm thấy trang nào")
                .foregroundStyle(.secondary)
        } else {
            Section("Kết quả") {
                ForEach(matches) { page in
                    NavigationLink(value: SidebarItem.page(page)) {
                        VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                            PageRowLabel(page: page)
                            if let path = page.locationPath {
                                Text(path)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
    }

    /// While selecting, the tree is shown flat so items in different folders can be picked together.
    @ViewBuilder
    private var selectionSections: some View {
        if !foldersByPath.isEmpty {
            Section("Thư mục") {
                ForEach(foldersByPath) { folder in
                    LibrarySelectableRow(
                        id: folder.persistentModelID,
                        title: folder.name,
                        subtitle: folder.parent?.path,
                        systemImage: "folder.fill",
                        selectedItemIDs: $selectedItemIDs
                    ) { hapticTrigger.fire(.selection) }
                }
            }
        }
        if !pagesByPath.isEmpty {
            Section("Trang") {
                ForEach(pagesByPath) { page in
                    LibrarySelectableRow(
                        id: page.persistentModelID,
                        title: page.displayTitle,
                        subtitle: page.locationPath,
                        systemImage: NotePage.defaultSystemImage,
                        icon: page.icon,
                        selectedItemIDs: $selectedItemIDs
                    ) { hapticTrigger.fire(.selection) }
                }
            }
        }
    }

    private var sortedRootFolders: [StudyFolder] {
        rootFolders.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var foldersByPath: [StudyFolder] {
        allFolders.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    private var pagesByPath: [NotePage] {
        allPages.sorted {
            (($0.locationPath ?? "") + "/" + $0.displayTitle).localizedStandardCompare(($1.locationPath ?? "") + "/" + $1.displayTitle) == .orderedAscending
        }
    }

    private var selectedFolders: [StudyFolder] {
        allFolders.filter { selectedItemIDs.contains($0.persistentModelID) }
    }

    private var selectedPages: [NotePage] {
        allPages.filter { selectedItemIDs.contains($0.persistentModelID) }
    }

    private var allItemIDs: Set<PersistentIdentifier> {
        Set(allFolders.map(\.persistentModelID) + allPages.map(\.persistentModelID))
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Chưa có trang", systemImage: "doc.text")
        } description: {
            Text("Ghi chép ngữ pháp, bảng chia động từ và mẫu câu tiếng Đức.")
        } actions: {
            Button("Trang mới") { createPage(in: .top) }
                .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        #if os(iOS)
        ToolbarItem(placement: .navigation) {
            Button("Cài đặt", systemImage: "gearshape") { activeSheet = .settings }
        }
        #endif
        if isSelecting {
            ToolbarItem(placement: .primaryAction) {
                Button(selectedItemIDs == allItemIDs ? String(localized: "Bỏ chọn tất cả", bundle: .appLanguage) : String(localized: "Chọn tất cả", bundle: .appLanguage)) {
                    withMotionAwareAnimation {
                        selectedItemIDs = selectedItemIDs == allItemIDs ? [] : allItemIDs
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Xong", action: endSelection)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Trang mới", systemImage: "doc.badge.plus") { createPage(in: .top) }
                    Button("Thư mục mới", systemImage: "folder.badge.plus") { activeSheet = .newFolder(parent: nil) }
                    if !(allFolders.isEmpty && allPages.isEmpty) {
                        Divider()
                        Button("Chọn nhiều mục", systemImage: "checkmark.circle") {
                            withMotionAwareAnimation { isSelecting = true }
                        }
                    }
                } label: {
                    Label("Thêm", systemImage: "plus")
                }
            }
        }
    }

    @ViewBuilder
    private func sheetContent(for sheet: PagesSheet) -> some View {
        switch sheet {
        case .settings:
            SettingsView()
        case .newFolder(let parentFolder):
            FolderEditorSheet(folder: nil, parentFolder: parentFolder, kind: .pages)
        case .renameFolder(let folder):
            FolderEditorSheet(folder: folder, parentFolder: folder.parent, kind: .pages)
        case .moveFolder(let folder):
            MoveDestinationSheet(itemName: folder.name, currentFolder: folder.parent, movingFolder: folder, kind: .pages) { destination in
                move(folder, to: destination)
            }
        case .movePage(let page):
            MoveDestinationSheet(itemName: page.displayTitle, currentLocation: LibraryOrganizer.currentLocation(of: page), movingPages: [page]) { destination in
                move(page, to: destination)
            }
        case .moveSelection:
            MoveDestinationSheet(
                itemName: String(localized: "\(selectedItemIDs.count) mục", bundle: .appLanguage),
                currentLocation: .top,
                movingPages: selectedPages,
                marksCurrentLocation: false
            ) { destination in
                moveSelection(to: destination)
            }
        }
    }

    // MARK: - Actions

    private var actions: LibraryActions {
        LibraryActions(
            createStudySet: { _ in },
            importStudySet: { _ in },
            createFolder: { parentFolder in activeSheet = .newFolder(parent: parentFolder) },
            renameFolder: { folder in activeSheet = .renameFolder(folder) },
            moveFolder: { folder in activeSheet = .moveFolder(folder) },
            deleteFolder: { folder in folderPendingDeletion = folder },
            moveStudySet: { _ in },
            duplicateStudySet: { _ in },
            deleteStudySet: { _ in },
            dropItems: { droppedItems, destination in handleDrop(droppedItems, into: destination) },
            createPage: { destination in createPage(in: destination) },
            movePage: { page in activeSheet = .movePage(page) },
            duplicatePage: { page in
                let copy = withMotionAwareAnimation { LibraryOrganizer.duplicate(page, context: modelContext) }
                selection = .page(copy)
                hapticTrigger.fire(.success)
            },
            deletePage: { page in pagePendingDeletion = page }
        )
    }

    private func createPage(in destination: LibraryDestination) {
        let page = withMotionAwareAnimation { LibraryOrganizer.createPage(in: destination, context: modelContext) }
        selection = .page(page)
        hapticTrigger.fire(.success)
    }

    private func handleDrop(_ droppedItems: [LibraryItemTransfer], into destination: LibraryDestination) -> Bool {
        var didMoveAnything = false
        for droppedItem in droppedItems {
            switch droppedItem.kind {
            case .page:
                guard let page = modelContext.model(for: droppedItem.modelIdentifier) as? NotePage else { continue }
                didMoveAnything = move(page, to: destination) || didMoveAnything
            case .folder:
                guard let folder = modelContext.model(for: droppedItem.modelIdentifier) as? StudyFolder,
                      folder.contentKind == .pages else { continue }
                if case .page = destination {
                    moveErrorMessage = LibraryOrganizer.MoveError.folderIntoPage.localizedDescription
                    continue
                }
                didMoveAnything = move(folder, to: destination.folder) || didMoveAnything
            case .studySet:
                continue
            }
        }
        return didMoveAnything
    }

    @discardableResult
    private func move(_ page: NotePage, to destination: LibraryDestination) -> Bool {
        do {
            try withMotionAwareAnimation { try LibraryOrganizer.move(page, to: destination) }
            hapticTrigger.fire(.success)
            return true
        } catch {
            moveErrorMessage = error.localizedDescription
            hapticTrigger.fire(.failure)
            return false
        }
    }

    @discardableResult
    private func move(_ folder: StudyFolder, to destination: StudyFolder?) -> Bool {
        do {
            try withMotionAwareAnimation { try LibraryOrganizer.move(folder, to: destination) }
            hapticTrigger.fire(.success)
            return true
        } catch {
            moveErrorMessage = error.localizedDescription
            hapticTrigger.fire(.failure)
            return false
        }
    }

    private func moveSelection(to destination: LibraryDestination) {
        let result = withMotionAwareAnimation {
            LibraryOrganizer.move(folders: selectedFolders, pages: selectedPages, to: destination)
        }
        if result.skippedNames.isEmpty {
            hapticTrigger.fire(.success)
        } else {
            let names = result.skippedNames.formatted(.list(type: .and))
            moveErrorMessage = String(localized: "Không thể chuyển \(names) tới vị trí này. Các mục còn lại đã được chuyển.", bundle: .appLanguage)
            hapticTrigger.fire(.warning)
        }
        endSelection()
    }

    private func deleteSelection() {
        if let selectedPage = selection?.page, selectedPages.contains(where: { selectedPage.isWithin($0) }) {
            selection = nil
        }
        withMotionAwareAnimation {
            LibraryOrganizer.delete(folders: selectedFolders, studySets: [], pages: selectedPages, context: modelContext)
        }
        hapticTrigger.fire(.warning)
        endSelection()
    }

    private func endSelection() {
        withMotionAwareAnimation {
            isSelecting = false
            selectedItemIDs = []
        }
    }

    private func delete(_ page: NotePage) {
        if let selectedPage = selection?.page, selectedPage.isWithin(page) {
            selection = nil
        }
        withMotionAwareAnimation { LibraryOrganizer.deletePage(page, context: modelContext) }
        pagePendingDeletion = nil
    }

    private func delete(_ folder: StudyFolder) {
        withMotionAwareAnimation { LibraryOrganizer.deleteFolder(folder, context: modelContext) }
        folderPendingDeletion = nil
    }

    private func isPresenting<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(
            get: { value.wrappedValue != nil },
            set: { isPresented in
                if !isPresented { value.wrappedValue = nil }
            }
        )
    }
}

private enum PagesSheet: Identifiable {
    case settings
    case newFolder(parent: StudyFolder?)
    case renameFolder(StudyFolder)
    case moveFolder(StudyFolder)
    case movePage(NotePage)
    case moveSelection

    var id: String {
        switch self {
        case .settings: "settings"
        case .newFolder(let parentFolder): "newFolder-\(parentFolder?.persistentModelID.hashValue ?? 0)"
        case .renameFolder(let folder): "rename-\(folder.persistentModelID.hashValue)"
        case .moveFolder(let folder): "moveFolder-\(folder.persistentModelID.hashValue)"
        case .movePage(let page): "movePage-\(page.persistentModelID.hashValue)"
        case .moveSelection: "moveSelection"
        }
    }
}
