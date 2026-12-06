import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Paste text or pick files, preview the parsed cards and import — like Quizlet's import dialog.
/// `# Title` lines (or picking several files) create several study sets in one go.
struct ImportView: View {
    var onImported: (StudySet) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: ImportViewModel
    @State private var isShowingFileImporter = false
    @State private var completedSummary: ImportSummary?
    @State private var hapticTrigger = HapticTrigger()

    init(target: ImportTarget, destinationFolder: StudyFolder? = nil, onImported: @escaping (StudySet) -> Void = { _ in }) {
        _viewModel = State(initialValue: ImportViewModel(target: target, destinationFolder: destinationFolder))
        self.onImported = onImported
    }

    var body: some View {
        NavigationStack {
            Form {
                if viewModel.isMultiSetImport {
                    Section {
                        TextField("VD: Tiếng Đức A1", text: $viewModel.folderName)
                    } header: {
                        Text("Thư mục mới (tùy chọn)")
                    } footer: {
                        Text("Đặt tên để gom các học phần vào một thư mục mới. Để trống thì tạo ngay tại \(viewModel.destinationFolder?.path ?? String(localized: "Thư viện", bundle: .appLanguage)).")
                    }
                } else if !viewModel.isUpdatingExistingSet {
                    Section("Tiêu đề học phần") {
                        TextField("VD: Từ vựng Lektion 1", text: $viewModel.title)
                    }
                }

                Section {
                    TextEditor(text: $viewModel.rawText)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 160)
                        .answerInputStyle()
                    HStack {
                        Button("Dán", systemImage: "doc.on.clipboard") { viewModel.pasteFromClipboard() }
                        Spacer()
                        Button(viewModel.isUpdatingExistingSet ? String(localized: "Chọn tệp…", bundle: .appLanguage) : String(localized: "Chọn một hoặc nhiều tệp…", bundle: .appLanguage), systemImage: "folder") {
                            isShowingFileImporter = true
                        }
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("Dữ liệu")
                } footer: {
                    if viewModel.isUpdatingExistingSet {
                        Text("Dán dữ liệu từ Quizlet, Word, Excel, Google Docs… hoặc chọn tệp .txt / .csv.")
                    } else {
                        Text("Dán dữ liệu từ Quizlet, Word, Excel, Google Docs… hoặc chọn tệp .txt / .csv. Muốn tạo nhiều học phần cùng lúc, thêm một dòng tiêu đề bắt đầu bằng # trước mỗi nhóm thẻ (VD: # Lektion 1), hoặc chọn nhiều tệp — mỗi tệp thành một học phần.")
                    }
                }

                SeparatorPickerSection(
                    separators: $viewModel.separators,
                    termTitle: String(localized: "Giữa thuật ngữ và định nghĩa", bundle: .appLanguage),
                    cardTitle: String(localized: "Giữa các thẻ", bundle: .appLanguage)
                )

                if viewModel.isUpdatingExistingSet {
                    Section {
                        Picker("Cách cập nhật", selection: $viewModel.strategy) {
                            ForEach(ImportStrategy.allCases) { strategy in
                                Text(strategy.title).tag(strategy)
                            }
                        }
                    } footer: {
                        Text(viewModel.strategy.explanation)
                    }
                }

                if viewModel.isMultiSetImport {
                    plannedSetsSection
                }
                previewSection
            }
            .formStyle(.grouped)
            .navigationTitle(viewModel.isUpdatingExistingSet ? String(localized: "Cập nhật bằng nhập", bundle: .appLanguage) : String(localized: "Nhập dữ liệu", bundle: .appLanguage))
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Group {
                        if viewModel.isMultiSetImport {
                            Button("Tạo \(viewModel.plannedSets.count) học phần", action: importCards)
                        } else {
                            Button("Nhập \(viewModel.parsedCards.count) thẻ", action: importCards)
                        }
                    }
                    .disabled(!viewModel.canImport)
                }
            }
            .fileImporter(
                isPresented: $isShowingFileImporter,
                allowedContentTypes: [.plainText, .tabSeparatedText, .commaSeparatedText, .text],
                allowsMultipleSelection: !viewModel.isUpdatingExistingSet
            ) { result in
                switch result {
                case .success(let fileURLs): viewModel.loadFiles(at: fileURLs)
                case .failure(let error):
                    viewModel.errorMessage = error.localizedDescription
                    hapticTrigger.fire(.failure)
                }
            }
            .alert("Không thể đọc tệp", isPresented: isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .alert("Đã nhập xong", isPresented: isShowingSummary) {
                Button("OK") { dismiss() }
            } message: {
                Text(completedSummary?.description ?? "")
            }
        }
        .hapticFeedback(hapticTrigger)
        .macSheetFrame(minWidth: 640, minHeight: 640)
    }

    private var plannedSetsSection: some View {
        Section {
            ForEach(Array(viewModel.plannedSets.enumerated()), id: \.offset) { _, plannedSet in
                HStack(spacing: Spacing.small) {
                    Image(systemName: "rectangle.stack")
                        .foregroundStyle(.tint)
                        .frame(width: 24)
                    Text(plannedSet.title)
                        .lineLimit(2)
                    Spacer(minLength: Spacing.xSmall)
                    Text("\(plannedSet.cards.count) thẻ")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Sẽ tạo \(viewModel.plannedSets.count) học phần · \(viewModel.parsedCards.count) thẻ")
        }
    }

    private var previewSection: some View {
        Section {
            if viewModel.parsedCards.isEmpty {
                Text("Chưa có thẻ nào. Kiểm tra lại dữ liệu và ký tự phân tách.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(viewModel.previewCards.enumerated()), id: \.offset) { index, parsedCard in
                    HStack(alignment: .top, spacing: Spacing.small) {
                        Text("\(index + 1)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 32, alignment: .trailing)
                        Text(parsedCard.term)
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(parsedCard.definition)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.callout)
                }
            }
        } header: {
            Text("Xem trước · \(viewModel.parsedCards.count) thẻ")
        } footer: {
            if viewModel.parsedCards.count > ImportViewModel.previewCardLimit {
                Text("Chỉ hiển thị \(ImportViewModel.previewCardLimit) thẻ đầu tiên.")
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.errorMessage = nil }
            }
        )
    }

    private var isShowingSummary: Binding<Bool> {
        Binding(
            get: { completedSummary != nil },
            set: { isPresented in
                if !isPresented { completedSummary = nil }
            }
        )
    }

    private func importCards() {
        let result = viewModel.performImport(in: modelContext)
        hapticTrigger.fire(.success)
        onImported(result.studySet)
        if viewModel.isUpdatingExistingSet {
            completedSummary = result.summary
        } else if result.createdSetCount > 1 {
            completedSummary = ImportSummary(addedCount: viewModel.parsedCards.count, createdSetCount: result.createdSetCount)
        } else {
            dismiss()
        }
    }
}
