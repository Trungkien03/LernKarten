import SwiftData
import SwiftUI

/// The library: a tree of folders and study sets, with creating, importing, moving and deleting.
struct LibraryView: View {
    @Binding var selection: SidebarItem?

    @Environment(\.modelContext) private var modelContext
    // Only flashcard folders: page folders are shown by `PagesLibraryView`.
    @Query(filter: #Predicate<StudyFolder> { $0.parent == nil && $0.contentKindRawValue == "" }) private var rootFolders: [StudyFolder]
    @Query(filter: #Predicate<StudySet> { $0.folder == nil }, sort: \StudySet.updatedAt, order: .reverse)
    private var rootStudySets: [StudySet]
    @Query(filter: #Predicate<StudyFolder> { $0.contentKindRawValue == "" }) private var allFolders: [StudyFolder]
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
        .navigationTitle("library.title")
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                selectionActionBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .motionAwareAnimation(AppAnimation.standard, value: isSelecting)
        .confirmationDialog(
            String(localized: "library.deleteSelection.title \(selectedItemIDs.count)", bundle: .appLanguage),
            isPresented: $isShowingDeleteSelectionConfirmation,
            titleVisibility: .visible
        ) {
            Button("common.delete", role: .destructive, action: deleteSelection)
        } message: {
            Text("library.deleteSelection.message")
        }
        // Dropping onto the list itself (outside any folder) moves the item to the top level.
        .dropDestination(for: LibraryItemTransfer.self) { droppedItems, _ in
            handleDrop(droppedItems, into: .top)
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
            String(localized: "library.deleteStudySet.title", bundle: .appLanguage),
            isPresented: isPresenting($studySetPendingDeletion),
            titleVisibility: .visible,
            presenting: studySetPendingDeletion
        ) { studySet in
            Button("library.action.deleteNamed \(studySet.title)", role: .destructive) { delete(studySet) }
        } message: { studySet in
            Text("library.deleteStudySet.message \(studySet.cardList.count)")
        }
        .confirmationDialog(
            String(localized: "library.deleteFolder.title", bundle: .appLanguage),
            isPresented: isPresenting($folderPendingDeletion),
            titleVisibility: .visible,
            presenting: folderPendingDeletion
        ) { folder in
            Button("library.action.deleteFolderNamed \(folder.name)", role: .destructive) { delete(folder) }
        } message: { folder in
            Text("library.deleteFolder.message \(folder.totalStudySetCount) \(folder.parent?.name ?? String(localized: "library.title", bundle: .appLanguage))")
        }
        .alert("move.error.title", isPresented: isPresenting($moveErrorMessage)) {
            Button("common.ok", role: .cancel) {}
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
            Section("library.folders") {
                ForEach(sortedRootFolders) { folder in
                    FolderTreeRow(folder: folder, actions: actions)
                }
            }
        }
        if !rootStudySets.isEmpty {
            Section("library.studySets") {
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
            Section("library.folders") {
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
            Section("library.studySets") {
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
        LibrarySelectableRow(id: id, title: title, subtitle: subtitle, systemImage: systemImage, selectedItemIDs: $selectedItemIDs) {
            hapticTrigger.fire(.selection)
        }
    }

    private var selectionActionBar: some View {
        LibrarySelectionBar(
            selectedCount: selectedItemIDs.count,
            hint: String(localized: "library.selection.hint", bundle: .appLanguage),
            onMove: { activeSheet = .moveSelection },
            onDelete: { isShowingDeleteSelectionConfirmation = true }
        )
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
            moveErrorMessage = String(localized: "library.error.moveIntoItselfPartial \(names)", bundle: .appLanguage)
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
            ReviewRowLabel()
        }
    }

    private var sortedRootFolders: [StudyFolder] {
        rootFolders.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        #if os(iOS)
        ToolbarItem(placement: .navigation) {
            Button("settings.title", systemImage: "gearshape") { activeSheet = .settings }
        }
        #endif
        if isSelecting {
            ToolbarItem(placement: .primaryAction) {
                Button(selectedItemIDs == allItemIDs ? String(localized: "common.deselectAll", bundle: .appLanguage) : String(localized: "common.selectAll", bundle: .appLanguage)) {
                    withMotionAwareAnimation {
                        selectedItemIDs = selectedItemIDs == allItemIDs ? [] : allItemIDs
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("common.done", action: endSelection)
            }
        } else {
            libraryToolbarItems
        }
    }

    @ToolbarContentBuilder
    private var libraryToolbarItems: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("statistics.title", systemImage: "chart.bar.xaxis") { activeSheet = .statistics }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("library.newStudySet", systemImage: "square.and.pencil") { activeSheet = .newStudySet(nil) }
                Button("library.newFolder", systemImage: "folder.badge.plus") { activeSheet = .newFolder(parent: nil) }
                Divider()
                Button("library.action.importTextOrFile", systemImage: "square.and.arrow.down") { activeSheet = .importStudySet(nil) }
                if !(allFolders.isEmpty && allStudySets.isEmpty) {
                    Divider()
                    Button("common.selectItems", systemImage: "checkmark.circle") {
                        withMotionAwareAnimation { isSelecting = true }
                    }
                }
            } label: {
                Label("common.add", systemImage: "plus")
            }
        }
    }

    private var emptyLibraryView: some View {
        ContentUnavailableView {
            Label("library.empty.title", systemImage: "books.vertical")
        } description: {
            Text("library.empty.message")
        } actions: {
            Button("import.title") { activeSheet = .importStudySet(nil) }
                .buttonStyle(.borderedProminent)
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
                itemName: String(localized: "common.itemCount \(selectedItemIDs.count)", bundle: .appLanguage),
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

    private func handleDrop(_ droppedItems: [LibraryItemTransfer], into libraryDestination: LibraryDestination) -> Bool {
        // Study sets and folders only go into folders (or the top level).
        if case .page = libraryDestination { return false }
        let destination = libraryDestination.folder
        var didMoveAnything = false
        for droppedItem in droppedItems {
            switch droppedItem.kind {
            case .studySet:
                guard let studySet = modelContext.model(for: droppedItem.modelIdentifier) as? StudySet else { continue }
                withMotionAwareAnimation { LibraryOrganizer.move(studySet, to: destination) }
                didMoveAnything = true
            case .folder:
                guard let folder = modelContext.model(for: droppedItem.modelIdentifier) as? StudyFolder,
                      folder.contentKind == .studySets else { continue }
                didMoveAnything = move(folder, to: destination) || didMoveAnything
            case .page:
                continue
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

/// The Review row's label. It owns the starred-cards query, so saving a card refreshes only this
/// row instead of the whole library tree.
private struct ReviewRowLabel: View {
    @Query(filter: #Predicate<Flashcard> { $0.isStarred }) private var starredCards: [Flashcard]

    /// Starred cards whose study set still exists.
    private var liveStarredCardCount: Int {
        starredCards.filter { $0.studySet != nil }.count
    }

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: "star.fill")
                .foregroundStyle(.yellow)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                Text("review.title")
                    .font(.headline)
                Text("library.review.subtitle")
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "library.review.accessibilityLabel \(liveStarredCardCount)", bundle: .appLanguage))
    }
}
