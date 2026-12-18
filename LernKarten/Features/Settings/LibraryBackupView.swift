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
                Button("Sao lưu thư viện…", systemImage: "square.and.arrow.up") { exportLibrary() }
                    .disabled(studySets.isEmpty)
            } header: {
                Text("Sao lưu")
            } footer: {
                Text("Lưu \(studySets.count) học phần và \(cards.count) thẻ vào một tệp, gồm thư mục, thẻ gắn sao, tiến độ từng thẻ, vị trí Thẻ ghi nhớ, lịch sử hoạt động và các phiên học dở trên thiết bị này.")
            }

            Section {
                Button("Khôi phục từ tệp sao lưu…", systemImage: "square.and.arrow.down") { isShowingImporter = true }
            } header: {
                Text("Khôi phục")
            } footer: {
                Text("Dùng để chuyển thư viện sang tài khoản iCloud khác hoặc sang bản phát hành của ứng dụng. Dữ liệu khôi phục được đồng bộ qua iCloud như bình thường.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sao lưu & khôi phục")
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
                resultMessage = String(localized: "Đã lưu tệp sao lưu.", bundle: .appLanguage)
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
            "Khôi phục thư viện?",
            isPresented: isShowingRestoreConfirmation,
            titleVisibility: .visible,
            presenting: pendingRestore
        ) { backup in
            Button("Thay thế toàn bộ thư viện", role: .destructive) { restore(backup, replacingExisting: true) }
            Button("Thêm vào thư viện hiện tại") { restore(backup, replacingExisting: false) }
        } message: { backup in
            Text("Tệp sao lưu ngày \(backup.exportedAt.formatted(date: .abbreviated, time: .shortened)) có \(backup.studySets.count) học phần, \(backup.cardCount) thẻ và \(backup.pageCount) trang. \"Thay thế\" xóa thư viện hiện tại trên mọi thiết bị dùng chung iCloud rồi khôi phục y như tệp sao lưu.")
        }
        .alert("Hoàn tất", isPresented: isShowingResult) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(resultMessage ?? "")
        }
        .alert("Không thể thực hiện", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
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
            errorMessage = String(localized: "Tệp này không phải tệp sao lưu LernKarten.", bundle: .appLanguage)
        }
    }

    private func restore(_ backup: LibraryBackup, replacingExisting: Bool) {
        do {
            let summary = try LibraryBackupService.restore(backup, into: modelContext, replacingExisting: replacingExisting)
            hapticTrigger.fire(.success)
            resultMessage = String(localized: "Đã khôi phục \(summary.studySetCount) học phần, \(summary.cardCount) thẻ và \(summary.pageCount) trang.", bundle: .appLanguage)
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
