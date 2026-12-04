import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Paste text or pick a file, preview the parsed cards and import — like Quizlet's import dialog.
struct ImportView: View {
    var onImported: (StudySet) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: ImportViewModel
    @State private var isShowingFileImporter = false
    @State private var completedSummary: ImportSummary?
    @State private var hapticTrigger = HapticTrigger()

    init(target: ImportTarget, onImported: @escaping (StudySet) -> Void = { _ in }) {
        _viewModel = State(initialValue: ImportViewModel(target: target))
        self.onImported = onImported
    }

    var body: some View {
        NavigationStack {
            Form {
                if !viewModel.isUpdatingExistingSet {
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
                        Button("Chọn tệp…", systemImage: "folder") { isShowingFileImporter = true }
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("Dữ liệu")
                } footer: {
                    Text("Dán dữ liệu từ Quizlet, Word, Excel, Google Docs… hoặc chọn tệp .txt / .csv.")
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
                    Button("Nhập \(viewModel.parsedCards.count) thẻ", action: importCards)
                        .disabled(!viewModel.canImport)
                }
            }
            .fileImporter(
                isPresented: $isShowingFileImporter,
                allowedContentTypes: [.plainText, .tabSeparatedText, .commaSeparatedText, .text]
            ) { result in
                switch result {
                case .success(let fileURL): viewModel.loadFile(at: fileURL)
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
        } else {
            dismiss()
        }
    }
}
