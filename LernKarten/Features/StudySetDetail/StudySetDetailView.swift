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
    @State private var isSelectingCards = false
    @State private var selectedCardIDs: Set<PersistentIdentifier> = []
    @State private var isShowingDeleteSelectionConfirmation = false
    @State private var hapticTrigger = HapticTrigger()

    var body: some View {
        let visibleCards = filteredCards

        List {
            Section {
                headerView
            }

            Section {
                StudyModeGrid(subtitleOverrides: studyModeSubtitles) { mode in
                    StudySource.savePendingChanges(modelContext)
                    selectedStudyMode = mode
                }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } header: {
                Text("Chế độ học")
            }

            Section {
                ForEach(visibleCards) { card in
                    cardRow(for: card)
                }
            } header: {
                cardListHeader(visibleCardCount: visibleCards.count)
            }
        }
        .navigationTitle(studySet.title)
        .inlineNavigationTitleDisplay()
        .searchable(text: $searchText, prompt: String(localized: "Tìm thuật ngữ hoặc định nghĩa", bundle: .appLanguage))
        .navigationDestination(item: $selectedStudyMode) { mode in
            StudyModeDestination(mode: mode, source: .studySet(studySet))
        }
        .toolbar { toolbarContent }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(for: sheet)
        }
        .safeAreaInset(edge: .bottom) {
            if isSelectingCards {
                selectionActionBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .motionAwareAnimation(AppAnimation.standard, value: isSelectingCards)
        .hapticFeedback(hapticTrigger)
        #if DEBUG
        .task { await openScreenshotScreen() }
        #endif
        .confirmationDialog(
            "Xóa \(selectedCardIDs.count) thẻ đã chọn?",
            isPresented: $isShowingDeleteSelectionConfirmation,
            titleVisibility: .visible
        ) {
            Button("Xóa", role: .destructive, action: deleteSelectedCards)
        } message: {
            Text("Thẻ và tiến độ học của chúng sẽ bị xóa vĩnh viễn.")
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
            Button {
                activeSheet = .statistics
            } label: {
                Label("Xem thống kê chi tiết", systemImage: "chart.bar.xaxis")
                    .font(.subheadline.weight(.medium))
            }
            .buttonStyle(.borderless)
            .padding(.top, Spacing.xxSmall)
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

    // MARK: - Cards & selection

    @ViewBuilder
    private func cardRow(for card: Flashcard) -> some View {
        let isSelected = selectedCardIDs.contains(card.persistentModelID)
        HStack(spacing: Spacing.small) {
            if isSelectingCards {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .symbolEffect(.bounce, value: isSelected)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel(isSelected ? String(localized: "Đã chọn", bundle: .appLanguage) : String(localized: "Chưa chọn", bundle: .appLanguage))
            }
            CardRow(card: card)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelectingCards {
                toggleSelection(of: card)
            } else {
                activeSheet = .cardStatistics(card)
            }
        }
        .onTapGesture(count: 2) {
            if !isSelectingCards { activeSheet = .editCard(card) }
        }
        .contextMenu { cardContextActions(for: card) }
        .swipeActions(edge: .trailing) {
            if !isSelectingCards { cardSwipeActions(for: card) }
        }
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.1) : nil)
    }

    @ViewBuilder
    private func cardSwipeActions(for card: Flashcard) -> some View {
        Button("Xóa", systemImage: "trash", role: .destructive) {
            withMotionAwareAnimation {
                modelContext.delete(card)
                studySet.markAsUpdated()
            }
        }
        Button("Di chuyển", systemImage: "arrow.right.doc.on.clipboard") {
            activeSheet = .cardDestination(.move, [card])
        }
        .tint(.indigo)
        Button("Sửa", systemImage: "pencil") {
            activeSheet = .editCard(card)
        }
        .tint(.blue)
    }

    @ViewBuilder
    private func cardContextActions(for card: Flashcard) -> some View {
        Button("Thống kê thẻ", systemImage: "chart.bar.xaxis") { activeSheet = .cardStatistics(card) }
        Button("Sửa", systemImage: "pencil") { activeSheet = .editCard(card) }
        Button(card.isStarred ? String(localized: "Bỏ khỏi Ôn tập", bundle: .appLanguage) : String(localized: "Thêm vào Ôn tập", bundle: .appLanguage),
               systemImage: card.isStarred ? "star.slash" : "star") {
            card.isStarred.toggle()
        }
        Divider()
        Button("Di chuyển tới học phần…", systemImage: "arrow.right.doc.on.clipboard") {
            activeSheet = .cardDestination(.move, [card])
        }
        Button("Sao chép tới học phần…", systemImage: "doc.on.doc") {
            activeSheet = .cardDestination(.copy, [card])
        }
        Button("Chọn nhiều thẻ", systemImage: "checkmark.circle") {
            withMotionAwareAnimation {
                isSelectingCards = true
                selectedCardIDs = [card.persistentModelID]
            }
        }
        Divider()
        Button("Xóa", systemImage: "trash", role: .destructive) {
            withMotionAwareAnimation {
                modelContext.delete(card)
                studySet.markAsUpdated()
            }
        }
    }

    private var selectionActionBar: some View {
        let hasSelection = !selectedCardIDs.isEmpty
        return VStack(spacing: Spacing.xSmall) {
            Text(hasSelection ? String(localized: "Đã chọn \(selectedCardIDs.count) thẻ", bundle: .appLanguage) : String(localized: "Chạm vào thẻ để chọn", bundle: .appLanguage))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            HStack(spacing: Spacing.small) {
                selectionActionButton("Di chuyển", systemImage: "arrow.right.doc.on.clipboard") {
                    activeSheet = .cardDestination(.move, selectedCards)
                }
                selectionActionButton("Sao chép", systemImage: "doc.on.doc") {
                    activeSheet = .cardDestination(.copy, selectedCards)
                }
                selectionActionButton(areAllSelectedStarred ? "Bỏ Ôn tập" : "Ôn tập", systemImage: areAllSelectedStarred ? "star.slash" : "star") {
                    toggleStarOnSelection()
                }
                selectionActionButton("Xóa", systemImage: "trash", role: .destructive) {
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
        .frame(maxWidth: ContentWidth.form)
    }

    private func selectionActionButton(
        _ title: LocalizedStringKey,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            VStack(spacing: Spacing.xxSmall) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(title)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: HitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }

    private var selectedCards: [Flashcard] {
        studySet.orderedCards.filter { selectedCardIDs.contains($0.persistentModelID) }
    }

    private var areAllSelectedStarred: Bool {
        let cards = selectedCards
        return !cards.isEmpty && cards.allSatisfy(\.isStarred)
    }

    private func toggleSelection(of card: Flashcard) {
        if selectedCardIDs.contains(card.persistentModelID) {
            selectedCardIDs.remove(card.persistentModelID)
        } else {
            selectedCardIDs.insert(card.persistentModelID)
        }
        hapticTrigger.fire(.selection)
    }

    private func endSelection() {
        withMotionAwareAnimation {
            isSelectingCards = false
            selectedCardIDs = []
        }
    }

    private func toggleStarOnSelection() {
        let shouldStar = !areAllSelectedStarred
        selectedCards.forEach { $0.isStarred = shouldStar }
        hapticTrigger.fire(.selection)
    }

    private func deleteSelectedCards() {
        withMotionAwareAnimation {
            selectedCards.forEach(modelContext.delete)
            studySet.markAsUpdated()
        }
        hapticTrigger.fire(.warning)
        endSelection()
    }

    private func transfer(_ cards: [Flashcard], operation: CardDestinationSheet.Operation, to destination: StudySet) {
        withMotionAwareAnimation {
            switch operation {
            case .move: LibraryOrganizer.move(cards, to: destination)
            case .copy: LibraryOrganizer.copy(cards, to: destination, context: modelContext)
            }
        }
        hapticTrigger.fire(.success)
        endSelection()
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isSelectingCards {
            ToolbarItem(placement: .primaryAction) {
                Button(selectedCardIDs.count == filteredCards.count ? String(localized: "Bỏ chọn tất cả", bundle: .appLanguage) : String(localized: "Chọn tất cả", bundle: .appLanguage)) {
                    withMotionAwareAnimation {
                        if selectedCardIDs.count == filteredCards.count {
                            selectedCardIDs = []
                        } else {
                            selectedCardIDs = Set(filteredCards.map(\.persistentModelID))
                        }
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Xong", action: endSelection)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button("Chọn", systemImage: "checkmark.circle") {
                    withMotionAwareAnimation { isSelectingCards = true }
                }
                .help("Chọn nhiều thẻ để di chuyển, sao chép hoặc xóa")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Thêm thẻ", systemImage: "plus") {
                    activeSheet = .newCard
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Thống kê học phần", systemImage: "chart.bar.xaxis") { activeSheet = .statistics }
                    Divider()
                    Button("Sửa thông tin học phần", systemImage: "pencil") { activeSheet = .editInfo }
                    Button("Di chuyển tới thư mục…", systemImage: "folder") { activeSheet = .moveToFolder }
                    Button("Nhân bản học phần", systemImage: "plus.square.on.square") { duplicateStudySet() }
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
    }

    private func duplicateStudySet() {
        LibraryOrganizer.duplicate(studySet, context: modelContext)
        hapticTrigger.fire(.success)
    }

    @ViewBuilder
    private func sheetContent(for sheet: DetailSheet) -> some View {
        switch sheet {
        case .newCard: CardEditorSheet(studySet: studySet, card: nil)
        case .editCard(let card): CardEditorSheet(studySet: studySet, card: card)
        case .editInfo: StudySetInfoEditor(studySet: studySet)
        case .statistics: StatisticsView(scope: .studySet(studySet)).pageSheetSizing()
        case .cardStatistics(let card): CardStatisticsView(card: card)
        case .updateImport: ImportView(target: .existingStudySet(studySet))
        case .export: ExportView(studySet: studySet)
        case .moveToFolder:
            MoveDestinationSheet(itemName: studySet.title, currentFolder: studySet.folder, movingFolder: nil) { destination in
                LibraryOrganizer.move(studySet, to: destination)
            }
        case .cardDestination(let operation, let cards):
            CardDestinationSheet(operation: operation, cardCount: cards.count, sourceStudySet: studySet) { destination in
                transfer(cards, operation: operation, to: destination)
            }
        }
    }

    private var studyModeSubtitles: [StudyMode: String] {
        var subtitles = StudyModeResumeSummary.subtitles(for: .studySet(studySet))
        if let resumePoint = FlashcardResumePoint(studySet: studySet) {
            subtitles[.flashcards] = String(localized: "Tiếp tục ở thẻ \(resumePoint.cardNumber.formatted(.number.locale(.appLanguage)))/\(resumePoint.totalCardCount.formatted(.number.locale(.appLanguage))) · đã xem \(studySet.flashcardViewedCount.formatted(.number.locale(.appLanguage)))", bundle: .appLanguage)
        }
        return subtitles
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

#if DEBUG
extension StudySetDetailView {
    private func openScreenshotScreen() async {
        guard let screen = ScreenshotDemoData.screen else { return }
        try? await Task.sleep(for: .milliseconds(400))
        if let mode = screen.studyMode {
            selectedStudyMode = mode
        } else if screen == .cardStatistics {
            let hardestCard = studySet.cardList.max { ($0.incorrectAnswerCount, $0.correctAnswerCount) < ($1.incorrectAnswerCount, $1.correctAnswerCount) }
            if let hardestCard { activeSheet = .cardStatistics(hardestCard) }
        }
    }
}
#endif

private enum DetailSheet: Identifiable {
    case newCard
    case editCard(Flashcard)
    case editInfo
    case statistics
    case cardStatistics(Flashcard)
    case updateImport
    case export
    case moveToFolder
    case cardDestination(CardDestinationSheet.Operation, [Flashcard])

    var id: String {
        switch self {
        case .newCard: "newCard"
        case .editCard(let card): "editCard-\(card.persistentModelID.hashValue)"
        case .editInfo: "editInfo"
        case .statistics: "statistics"
        case .cardStatistics(let card): "cardStatistics-\(card.persistentModelID.hashValue)"
        case .updateImport: "updateImport"
        case .export: "export"
        case .moveToFolder: "moveToFolder"
        case .cardDestination(let operation, let cards): "cards-\(operation)-\(cards.count)-\(cards.first?.persistentModelID.hashValue ?? 0)"
        }
    }
}
