import SwiftData
import SwiftUI

/// The library: a tree of folders and study sets, with creating, importing, moving and deleting.
struct LibraryView: View {
    @Binding var selection: SidebarItem?

    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<StudyFolder> { $0.parent == nil }) private var rootFolders: [StudyFolder]
    @Query(filter: #Predicate<StudySet> { $0.folder == nil }, sort: \StudySet.updatedAt, order: .reverse)
    private var rootStudySets: [StudySet]
    @Query(filter: #Predicate<Flashcard> { $0.isStarred }) private var starredCards: [Flashcard]
    @Query private var allFolders: [StudyFolder]
    @Query(sort: \StudySet.title) private var allStudySets: [StudySet]

    @State private var activeSheet: LibrarySheet?
    @State private var studySetPendingDeletion: StudySet?
    @State private var folderPendingDeletion: StudyFolder?
    @State private var moveErrorMessage: String?
    @State private var hapticTrigger = HapticTrigger()
    @State private var isSelecting = false
    @State private var selectedItemIDs: Set<PersistentIdentifier> = []
    @State private var isShowingDeleteSelectionConfirmation = false

    var body: some View {
        List(selection: $selection) {
            if isSelecting {
                selectionSections
            } else {
                librarySections
            }
        }
        .navigationTitle("Thư viện")
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                selectionActionBar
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
            Text("Học phần đã chọn và toàn bộ thẻ bên trong bị xóa vĩnh viễn. Với thư mục đã chọn, chỉ thư mục bị xóa; nội dung còn lại được chuyển ra ngoài.")
        }
        // Dropping onto the list itself (outside any folder) moves the item to the top level.
        .dropDestination(for: LibraryItemTransfer.self) { droppedItems, _ in
            handleDrop(droppedItems, into: nil)
        }
        .overlay {
            if sortedRootFolders.isEmpty && rootStudySets.isEmpty {
                emptyLibraryView
            }
        }
        .toolbar { toolbarContent }
        #if DEBUG
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            switch ScreenshotDemoData.screen {
            case .statistics, .statisticsBottom: activeSheet = .statistics
            case .settings, .storage: activeSheet = .settings
            case .importText: activeSheet = .importStudySet(nil)
            default: break
            }
        }
        #endif
        .sheet(item: $activeSheet) { sheet in
            sheetContent(for: sheet)
        }
        .confirmationDialog(
            String(localized: "Xóa học phần này?", bundle: .appLanguage),
            isPresented: isPresenting($studySetPendingDeletion),
            titleVisibility: .visible,
            presenting: studySetPendingDeletion
        ) { studySet in
            Button("Xóa \"\(studySet.title)\"", role: .destructive) { delete(studySet) }
        } message: { studySet in
            Text("\(studySet.cardList.count) thẻ và toàn bộ tiến độ học sẽ bị xóa vĩnh viễn.")
        }
        .confirmationDialog(
            String(localized: "Xóa thư mục này?", bundle: .appLanguage),
            isPresented: isPresenting($folderPendingDeletion),
            titleVisibility: .visible,
            presenting: folderPendingDeletion
        ) { folder in
            Button("Xóa thư mục \"\(folder.name)\"", role: .destructive) { delete(folder) }
        } message: { folder in
            Text("Chỉ xóa thư mục. \(folder.totalStudySetCount) học phần và các thư mục con bên trong sẽ được chuyển ra \(folder.parent?.name ?? "Thư viện").")
        }
        .alert("Không thể di chuyển", isPresented: isPresenting($moveErrorMessage)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(moveErrorMessage ?? "")
        }
        .hapticFeedback(hapticTrigger)
    }

    @ViewBuilder
    private var librarySections: some View {
        if !(sortedRootFolders.isEmpty && rootStudySets.isEmpty) {
            Section {
                reviewRow
            }
        }
        if !sortedRootFolders.isEmpty {
            Section("Thư mục") {
                ForEach(sortedRootFolders) { folder in
                    FolderTreeRow(folder: folder, actions: actions)
                }
            }
        }
        if !rootStudySets.isEmpty {
            Section("Học phần") {
                ForEach(rootStudySets) { studySet in
                    LibraryStudySetRow(studySet: studySet, actions: actions)
                }
            }
        }
    }

    // MARK: - Selecting several items

    /// While selecting, the tree is shown flat so items in different folders can be picked together.
    @ViewBuilder
    private var selectionSections: some View {
        if !foldersByPath.isEmpty {
            Section("Thư mục") {
                ForEach(foldersByPath) { folder in
                    selectableRow(
                        id: folder.persistentModelID,
                        title: folder.name,
                        subtitle: folder.parent?.path,
                        systemImage: "folder.fill"
                    )
                }
            }
        }
        if !allStudySets.isEmpty {
            Section("Học phần") {
                ForEach(allStudySets) { studySet in
                    selectableRow(
                        id: studySet.persistentModelID,
                        title: studySet.title,
                        subtitle: studySet.folder?.path,
                        systemImage: "rectangle.stack"
                    )
                }
            }
        }
    }

    private var foldersByPath: [StudyFolder] {
        allFolders.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    private func selectableRow(id: PersistentIdentifier, title: String, subtitle: String?, systemImage: String) -> some View {
        let isSelected = selectedItemIDs.contains(id)
        return HStack(spacing: Spacing.small) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .symbolEffect(.bounce, value: isSelected)
            Image(systemName: systemImage)
                .foregroundStyle(.tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                Text(title)
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: HitTarget.minimum)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelected {
                selectedItemIDs.remove(id)
            } else {
                selectedItemIDs.insert(id)
            }
            hapticTrigger.fire(.selection)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.1) : nil)
    }

    private var selectionActionBar: some View {
        let hasSelection = !selectedItemIDs.isEmpty
        return VStack(spacing: Spacing.xSmall) {
            Text(hasSelection ? String(localized: "Đã chọn \(selectedItemIDs.count) mục", bundle: .appLanguage) : String(localized: "Chạm để chọn thư mục hoặc học phần", bundle: .appLanguage))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            HStack(spacing: Spacing.small) {
                SelectionActionButton("Di chuyển", systemImage: "folder") {
                    activeSheet = .moveSelection
                }
                SelectionActionButton("Xóa", systemImage: "trash", role: .destructive) {
                    isShowingDeleteSelectionConfirmation = true
                }
            }
            .disabled(!hasSelection)
        }
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: CornerRadius.xLarge))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, Spacing.medium)
        .padding(.bottom, Spacing.xSmall)
    }

    private var selectedFolders: [StudyFolder] {
        allFolders.filter { selectedItemIDs.contains($0.persistentModelID) }
    }

    private var selectedStudySets: [StudySet] {
        allStudySets.filter { selectedItemIDs.contains($0.persistentModelID) }
    }

    private var allItemIDs: Set<PersistentIdentifier> {
        Set(allFolders.map(\.persistentModelID) + allStudySets.map(\.persistentModelID))
    }

    private func endSelection() {
        withMotionAwareAnimation {
            isSelecting = false
            selectedItemIDs = []
        }
    }

    private func moveSelection(to destination: StudyFolder?) {
        let result = withMotionAwareAnimation {
            LibraryOrganizer.move(folders: selectedFolders, studySets: selectedStudySets, to: destination)
        }
        if result.skippedFolders.isEmpty {
            hapticTrigger.fire(.success)
        } else {
            let names = result.skippedFolders.map(\.name).formatted(.list(type: .and))
            moveErrorMessage = String(localized: "Không thể chuyển \(names) vào chính nó hoặc thư mục con của nó. Các mục còn lại đã được chuyển.", bundle: .appLanguage)
            hapticTrigger.fire(.warning)
        }
        endSelection()
    }

    private func deleteSelection() {
        if let selectedStudySet = selection?.studySet, selectedItemIDs.contains(selectedStudySet.persistentModelID) {
            selection = nil
        }
        withMotionAwareAnimation {
            LibraryOrganizer.delete(folders: selectedFolders, studySets: selectedStudySets, context: modelContext)
        }
        hapticTrigger.fire(.warning)
        endSelection()
    }

    // MARK: - Subviews

    /// The Review list: every starred card from every study set.
    private var reviewRow: some View {
        NavigationLink(value: SidebarItem.review) {
            HStack(spacing: Spacing.small) {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                    Text("Ôn tập")
                        .font(.headline)
                    Text("Thẻ gắn sao từ mọi học phần")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: Spacing.xSmall)
                Text("\(liveStarredCardCount)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            .padding(.vertical, Spacing.xxSmall)
        }
        .accessibilityLabel(String(localized: "Ôn tập, \(liveStarredCardCount) thẻ", bundle: .appLanguage))
    }

    /// Starred cards whose study set still exists.
    private var liveStarredCardCount: Int {
        starredCards.filter { $0.studySet != nil }.count
    }

    private var sortedRootFolders: [StudyFolder] {
        rootFolders.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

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
            libraryToolbarItems
        }
    }

    @ToolbarContentBuilder
    private var libraryToolbarItems: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("Thống kê", systemImage: "chart.bar.xaxis") { activeSheet = .statistics }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Học phần mới", systemImage: "square.and.pencil") { activeSheet = .newStudySet(nil) }
                Button("Thư mục mới", systemImage: "folder.badge.plus") { activeSheet = .newFolder(parent: nil) }
                Divider()
                Button("Nhập từ văn bản / tệp", systemImage: "square.and.arrow.down") { activeSheet = .importStudySet(nil) }
                if !(allFolders.isEmpty && allStudySets.isEmpty) {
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

    private var emptyLibraryView: some View {
        ContentUnavailableView {
            Label("Chưa có học phần", systemImage: "books.vertical")
        } description: {
            Text("Nhập từ vựng giống Quizlet hoặc tải bộ từ vựng mẫu.")
        } actions: {
            Button("Nhập dữ liệu") { activeSheet = .importStudySet(nil) }
                .buttonStyle(.borderedProminent)
            Button("Tải dữ liệu mẫu") {
                selection = SampleDataSeeder.insertSampleSet(into: modelContext).map(SidebarItem.studySet)
            }
        }
    }

    @ViewBuilder
    private func sheetContent(for sheet: LibrarySheet) -> some View {
        switch sheet {
        case .settings:
            SettingsView()
        case .statistics:
            StatisticsView(scope: .library)
                .pageSheetSizing()
        case .newStudySet(let folder):
            StudySetInfoEditor(studySet: nil, folder: folder) { createdSet in
                selection = .studySet(createdSet)
            }
        case .importStudySet(let folder):
            ImportView(target: .newStudySet, destinationFolder: folder) { importedSet in
                selection = .studySet(importedSet)
            }
        case .newFolder(let parentFolder):
            FolderEditorSheet(folder: nil, parentFolder: parentFolder)
        case .renameFolder(let folder):
            FolderEditorSheet(folder: folder, parentFolder: folder.parent)
        case .moveStudySet(let studySet):
            MoveDestinationSheet(itemName: studySet.title, currentFolder: studySet.folder, movingFolder: nil) { destination in
                withMotionAwareAnimation { LibraryOrganizer.move(studySet, to: destination) }
                hapticTrigger.fire(.success)
            }
        case .moveSelection:
            MoveDestinationSheet(
                itemName: String(localized: "\(selectedItemIDs.count) mục", bundle: .appLanguage),
                currentFolder: nil,
                movingFolder: nil,
                marksCurrentLocation: false
            ) { destination in
                moveSelection(to: destination)
            }
        case .moveFolder(let folder):
            MoveDestinationSheet(itemName: folder.name, currentFolder: folder.parent, movingFolder: folder) { destination in
                move(folder, to: destination)
            }
        }
    }

    // MARK: - Actions

    private var actions: LibraryActions {
        LibraryActions(
            createStudySet: { folder in activeSheet = .newStudySet(folder) },
            importStudySet: { folder in activeSheet = .importStudySet(folder) },
            createFolder: { parentFolder in activeSheet = .newFolder(parent: parentFolder) },
            renameFolder: { folder in activeSheet = .renameFolder(folder) },
            moveFolder: { folder in activeSheet = .moveFolder(folder) },
            deleteFolder: { folder in folderPendingDeletion = folder },
            moveStudySet: { studySet in activeSheet = .moveStudySet(studySet) },
            duplicateStudySet: { studySet in
                let copiedSet = withMotionAwareAnimation { LibraryOrganizer.duplicate(studySet, context: modelContext) }
                selection = .studySet(copiedSet)
                hapticTrigger.fire(.success)
            },
            deleteStudySet: { studySet in studySetPendingDeletion = studySet },
            dropItems: { droppedItems, destination in handleDrop(droppedItems, into: destination) }
        )
    }

    private func handleDrop(_ droppedItems: [LibraryItemTransfer], into destination: StudyFolder?) -> Bool {
        var didMoveAnything = false
        for droppedItem in droppedItems {
            switch droppedItem.kind {
            case .studySet:
                guard let studySet = modelContext.model(for: droppedItem.modelIdentifier) as? StudySet else { continue }
                withMotionAwareAnimation { LibraryOrganizer.move(studySet, to: destination) }
                didMoveAnything = true
            case .folder:
                guard let folder = modelContext.model(for: droppedItem.modelIdentifier) as? StudyFolder else { continue }
                didMoveAnything = move(folder, to: destination) || didMoveAnything
            }
        }
        return didMoveAnything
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

    private func delete(_ studySet: StudySet) {
        if selection?.studySet == studySet {
            selection = nil
        }
        modelContext.delete(studySet)
        studySetPendingDeletion = nil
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

private enum LibrarySheet: Identifiable {
    case settings
    case statistics
    case newStudySet(StudyFolder?)
    case importStudySet(StudyFolder?)
    case newFolder(parent: StudyFolder?)
    case renameFolder(StudyFolder)
    case moveStudySet(StudySet)
    case moveFolder(StudyFolder)
    case moveSelection

    var id: String {
        switch self {
        case .settings: "settings"
        case .statistics: "statistics"
        case .newStudySet(let folder): "newStudySet-\(folder?.persistentModelID.hashValue ?? 0)"
        case .importStudySet(let folder): "import-\(folder?.persistentModelID.hashValue ?? 0)"
        case .newFolder(let parentFolder): "newFolder-\(parentFolder?.persistentModelID.hashValue ?? 0)"
        case .renameFolder(let folder): "rename-\(folder.persistentModelID.hashValue)"
        case .moveStudySet(let studySet): "moveSet-\(studySet.persistentModelID.hashValue)"
        case .moveFolder(let folder): "moveFolder-\(folder.persistentModelID.hashValue)"
        case .moveSelection: "moveSelection"
        }
    }
}
