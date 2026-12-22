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
                        TextField("import.newFolder.placeholder", text: $viewModel.folderName)
                    } header: {
                        Text("import.newFolder.label")
                    } footer: {
                        Text("import.newFolder.footer \(viewModel.destinationFolder?.path ?? String(localized: "library.title", bundle: .appLanguage))")
                    }
                } else if !viewModel.isUpdatingExistingSet {
                    Section("import.setTitle.label") {
                        TextField("import.setTitle.placeholder", text: $viewModel.title)
                    }
                }

                Section {
                    TextEditor(text: $viewModel.rawText)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 160)
                        .answerInputStyle()
                    HStack {
                        Button("import.action.paste", systemImage: "doc.on.clipboard") { viewModel.pasteFromClipboard() }
                        Spacer()
                        Button(viewModel.isUpdatingExistingSet ? String(localized: "import.action.chooseFile", bundle: .appLanguage) : String(localized: "import.action.chooseFiles", bundle: .appLanguage), systemImage: "folder") {
                            isShowingFileImporter = true
                        }
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("common.data")
                } footer: {
                    if viewModel.isUpdatingExistingSet {
                        Text("import.data.placeholder.multiple")
                    } else {
                        Text("import.data.placeholder.single")
                    }
                }

                SeparatorPickerSection(
                    separators: $viewModel.separators,
                    termTitle: String(localized: "import.separator.betweenTermAndDefinition", bundle: .appLanguage),
                    cardTitle: String(localized: "import.separator.betweenCards", bundle: .appLanguage)
                )

                if viewModel.isUpdatingExistingSet {
                    Section {
                        Picker("import.strategy.section", selection: $viewModel.strategy) {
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
            .navigationTitle(viewModel.isUpdatingExistingSet ? String(localized: "import.title.update", bundle: .appLanguage) : String(localized: "import.title", bundle: .appLanguage))
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Group {
                        if viewModel.isMultiSetImport {
                            Button("import.action.createSets \(viewModel.plannedSets.count)", action: importCards)
                        } else {
                            Button("import.action.importCards \(viewModel.parsedCards.count)", action: importCards)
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
            .alert("import.error.title", isPresented: isShowingError) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .alert("import.finished.title", isPresented: isShowingSummary) {
                Button("common.ok") { dismiss() }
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
                    Text("common.cardCount \(plannedSet.cards.count)")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("import.preview.setsToCreate \(viewModel.plannedSets.count) \(viewModel.parsedCards.count)")
        }
    }

    private var previewSection: some View {
        Section {
            if viewModel.parsedCards.isEmpty {
                Text("import.preview.empty")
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
            Text("import.preview.title \(viewModel.parsedCards.count)")
        } footer: {
            if viewModel.parsedCards.count > ImportViewModel.previewCardLimit {
                Text("import.preview.limited \(ImportViewModel.previewCardLimit)")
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
