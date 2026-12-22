import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Saves the whole library — with every card's progress — to a file, and restores it.
/// This is how a library moves to another iCloud account or environment, which sync cannot do.
struct LibraryBackupView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var studySets: [StudySet]
    @Query private var cards: [Flashcard]

    @State private var exportDocument: LibraryBackupDocument?
    @State private var isShowingExporter = false
    @State private var isShowingImporter = false
    @State private var pendingRestore: LibraryBackup?
    @State private var resultMessage: String?
    @State private var errorMessage: String?
    @State private var hapticTrigger = HapticTrigger()

    var body: some View {
        Form {
            Section {
                Button("backup.export.action", systemImage: "square.and.arrow.up") { exportLibrary() }
                    .disabled(studySets.isEmpty)
            } header: {
                Text("backup.export.section")
            } footer: {
                Text("backup.export.footer \(studySets.count) \(cards.count)")
            }

            Section {
                Button("backup.restore.action", systemImage: "square.and.arrow.down") { isShowingImporter = true }
            } header: {
                Text("common.restore")
            } footer: {
                Text("backup.restore.footer")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("backup.title")
        .inlineNavigationTitleDisplay()
        .hapticFeedback(hapticTrigger)
        .fileExporter(
            isPresented: $isShowingExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: LibraryBackupService.suggestedFileName()
        ) { result in
            switch result {
            case .success:
                hapticTrigger.fire(.success)
                resultMessage = String(localized: "backup.export.finished", bundle: .appLanguage)
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $isShowingImporter, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): readBackup(at: url)
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog(
            "backup.restore.confirmTitle",
            isPresented: isShowingRestoreConfirmation,
            titleVisibility: .visible,
            presenting: pendingRestore
        ) { backup in
            Button("backup.restore.replaceAll", role: .destructive) { restore(backup, replacingExisting: true) }
            Button("backup.restore.addToLibrary") { restore(backup, replacingExisting: false) }
        } message: { backup in
            Text("backup.restore.confirmMessage \(backup.exportedAt.formatted(date: .abbreviated, time: .shortened)) \(backup.studySets.count) \(backup.cardCount) \(backup.pageCount)")
        }
        .alert("common.finished", isPresented: isShowingResult) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(resultMessage ?? "")
        }
        .alert("backup.error.title", isPresented: isShowingError) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Actions

    private func exportLibrary() {
        do {
            let backup = try LibraryBackupService.makeBackup(from: modelContext)
            exportDocument = LibraryBackupDocument(data: try LibraryBackupService.encode(backup))
            isShowingExporter = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func readBackup(at url: URL) {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer { if isAccessing { url.stopAccessingSecurityScopedResource() } }
        do {
            pendingRestore = try LibraryBackupService.decode(Data(contentsOf: url))
        } catch let error as LibraryBackupError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = String(localized: "backup.error.invalidFile", bundle: .appLanguage)
        }
    }

    private func restore(_ backup: LibraryBackup, replacingExisting: Bool) {
        do {
            let summary = try LibraryBackupService.restore(backup, into: modelContext, replacingExisting: replacingExisting)
            hapticTrigger.fire(.success)
            resultMessage = String(localized: "backup.restore.finished \(summary.studySetCount) \(summary.cardCount) \(summary.pageCount)", bundle: .appLanguage)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Bindings

    private var isShowingRestoreConfirmation: Binding<Bool> {
        Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } })
    }

    private var isShowingResult: Binding<Bool> {
        Binding(get: { resultMessage != nil }, set: { if !$0 { resultMessage = nil } })
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }
}

/// The backup JSON, wrapped so `.fileExporter` can save it.
struct LibraryBackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

#Preview {
    NavigationStack { LibraryBackupView() }
        .modelContainer(ModelContainerFactory.preview)
}
