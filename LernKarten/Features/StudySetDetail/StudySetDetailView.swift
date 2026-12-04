import SwiftData
import SwiftUI

/// The study set home: progress, study modes and the browsable card list.
struct StudySetDetailView: View {
    @Bindable var studySet: StudySet

    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""
    @State private var cardFilter: CardFilter = .all
    @State private var activeSheet: DetailSheet?
    @State private var isShowingResetConfirmation = false
    @State private var selectedStudyMode: StudyMode?

    var body: some View {
        let visibleCards = filteredCards

        List {
            Section {
                headerView
            }

            Section {
                StudyModeGrid(subtitleOverrides: studyModeSubtitles) { mode in selectedStudyMode = mode }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } header: {
                Text("Chế độ học")
            }

            Section {
                ForEach(visibleCards) { card in
                    CardRow(card: card)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { activeSheet = .editCard(card) }
                        .contextMenu { cardActions(for: card) }
                        .swipeActions(edge: .trailing) { cardActions(for: card) }
                }
            } header: {
                cardListHeader(visibleCardCount: visibleCards.count)
            }
        }
        .navigationTitle(studySet.title)
        .inlineNavigationTitleDisplay()
        .searchable(text: $searchText, prompt: String(localized: "Tìm thuật ngữ hoặc định nghĩa"))
        .navigationDestination(item: $selectedStudyMode) { mode in
            StudyModeDestination(mode: mode, studySet: studySet)
        }
        .toolbar { toolbarContent }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(for: sheet)
        }
        .confirmationDialog("Đặt lại tiến độ học?", isPresented: $isShowingResetConfirmation, titleVisibility: .visible) {
            Button("Đặt lại", role: .destructive) { studySet.resetLearningProgress() }
        } message: {
            Text("Mọi thẻ sẽ trở về trạng thái \"Chưa học\".")
        }
    }

    // MARK: - Sections

    private var headerView: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                if let folder = studySet.folder {
                    HStack(spacing: Spacing.xxSmall) {
                        Image(systemName: "folder.fill")
                        Text(folder.path)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                Text(studySet.title)
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if !studySet.summary.isEmpty {
                    Text(studySet.summary)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, Spacing.xxSmall)
            HStack(spacing: Spacing.xLarge) {
                ForEach(LearnStage.allCases, id: \.self) { stage in
                    let stageCount = studySet.cardList.filter { $0.learnStage == stage }.count
                    VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                        Text("\(stageCount)")
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(stage.tintColor)
                            .contentTransition(.numericText())
                        Text(stage.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            StudyProgressBar(
                segments: [
                    .init(value: studySet.masteredCardCount, color: .green),
                    .init(value: studySet.cardList.filter { $0.learnStage == .learning }.count, color: .orange),
                ],
                total: studySet.cardList.count
            )
        }
        .padding(.vertical, Spacing.xxSmall)
        .motionAwareAnimation(AppAnimation.standard, value: studySet.masteredCardCount)
    }

    private func cardListHeader(visibleCardCount: Int) -> some View {
        HStack(spacing: Spacing.xSmall) {
            Text("Thuật ngữ trong học phần (\(visibleCardCount))")
                .contentTransition(.numericText())
            Spacer(minLength: Spacing.xSmall)
            Picker("Lọc", selection: $cardFilter) {
                ForEach(CardFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
        }
    }

    @ViewBuilder
    private func cardActions(for card: Flashcard) -> some View {
        Button("Xóa", systemImage: "trash", role: .destructive) {
            withMotionAwareAnimation {
                modelContext.delete(card)
                studySet.markAsUpdated()
            }
        }
        Button("Sửa", systemImage: "pencil") {
            activeSheet = .editCard(card)
        }
        .tint(.blue)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("Thêm thẻ", systemImage: "plus") {
                activeSheet = .newCard
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Sửa thông tin học phần", systemImage: "pencil") { activeSheet = .editInfo }
                Button("Di chuyển tới thư mục…", systemImage: "folder") { activeSheet = .moveToFolder }
                Divider()
                Button("Cập nhật bằng cách nhập", systemImage: "square.and.arrow.down") { activeSheet = .updateImport }
                Button("Xuất", systemImage: "square.and.arrow.up") { activeSheet = .export }
                Divider()
                Button("Đặt lại tiến độ học", systemImage: "arrow.counterclockwise", role: .destructive) {
                    isShowingResetConfirmation = true
                }
            } label: {
                Label("Tùy chọn", systemImage: "ellipsis.circle")
            }
        }
    }

    @ViewBuilder
    private func sheetContent(for sheet: DetailSheet) -> some View {
        switch sheet {
        case .newCard: CardEditorSheet(studySet: studySet, card: nil)
        case .editCard(let card): CardEditorSheet(studySet: studySet, card: card)
        case .editInfo: StudySetInfoEditor(studySet: studySet)
        case .updateImport: ImportView(target: .existingStudySet(studySet))
        case .export: ExportView(studySet: studySet)
        case .moveToFolder:
            MoveDestinationSheet(itemName: studySet.title, currentFolder: studySet.folder, movingFolder: nil) { destination in
                LibraryOrganizer.move(studySet, to: destination)
            }
        }
    }

    private var studyModeSubtitles: [StudyMode: String] {
        guard let resumePoint = FlashcardResumePoint(studySet: studySet) else { return [:] }
        return [.flashcards: String(localized: "Tiếp tục ở thẻ \(resumePoint.cardNumber.formatted())/\(resumePoint.totalCardCount.formatted()) · đã xem \(studySet.flashcardViewedCount.formatted())")]
    }

    // MARK: - Filtering

    private var filteredCards: [Flashcard] {
        let trimmedQuery = searchText.trimmingCharacters(in: .whitespaces)
        return studySet.orderedCards.filter { card in
            guard cardFilter.includes(card) else { return false }
            guard !trimmedQuery.isEmpty else { return true }
            return card.term.localizedCaseInsensitiveContains(trimmedQuery)
                || card.definition.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }
}

private enum DetailSheet: Identifiable {
    case newCard
    case editCard(Flashcard)
    case editInfo
    case updateImport
    case export
    case moveToFolder

    var id: String {
        switch self {
        case .newCard: "newCard"
        case .editCard(let card): "editCard-\(card.persistentModelID.hashValue)"
        case .editInfo: "editInfo"
        case .updateImport: "updateImport"
        case .export: "export"
        case .moveToFolder: "moveToFolder"
        }
    }
}
