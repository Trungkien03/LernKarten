import SwiftData
import SwiftUI

/// The library: a tree of folders and study sets, with creating, importing, moving and deleting.
struct LibraryView: View {
    @Binding var selectedStudySet: StudySet?

    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<StudyFolder> { $0.parent == nil }) private var rootFolders: [StudyFolder]
    @Query(filter: #Predicate<StudySet> { $0.folder == nil }, sort: \StudySet.updatedAt, order: .reverse)
    private var rootStudySets: [StudySet]

    @State private var activeSheet: LibrarySheet?
    @State private var studySetPendingDeletion: StudySet?
    @State private var folderPendingDeletion: StudyFolder?
    @State private var moveErrorMessage: String?
    @State private var hapticTrigger = HapticTrigger()

    var body: some View {
        List(selection: $selectedStudySet) {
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
        .navigationTitle("Thư viện")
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

    // MARK: - Subviews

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
        ToolbarItem(placement: .primaryAction) {
            Button("Thống kê", systemImage: "chart.bar.xaxis") { activeSheet = .statistics }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Học phần mới", systemImage: "square.and.pencil") { activeSheet = .newStudySet(nil) }
                Button("Thư mục mới", systemImage: "folder.badge.plus") { activeSheet = .newFolder(parent: nil) }
                Divider()
                Button("Nhập từ văn bản / tệp", systemImage: "square.and.arrow.down") { activeSheet = .importStudySet(nil) }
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
                selectedStudySet = SampleDataSeeder.insertSampleSet(into: modelContext)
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
                selectedStudySet = createdSet
            }
        case .importStudySet(let folder):
            ImportView(target: .newStudySet) { importedSet in
                LibraryOrganizer.move(importedSet, to: folder)
                selectedStudySet = importedSet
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
                selectedStudySet = copiedSet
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
        if selectedStudySet == studySet {
            selectedStudySet = nil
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
        }
    }
}
