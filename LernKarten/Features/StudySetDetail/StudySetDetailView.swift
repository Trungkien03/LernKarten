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
                Text("studyMode.section")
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
        .searchable(text: $searchText, prompt: String(localized: "studySet.search.prompt", bundle: .appLanguage))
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
            "studySet.deleteCards.title \(selectedCardIDs.count)",
            isPresented: $isShowingDeleteSelectionConfirmation,
            titleVisibility: .visible
        ) {
            Button("common.delete", role: .destructive, action: deleteSelectedCards)
        } message: {
            Text("studySet.deleteCards.message")
        }
        .confirmationDialog("studySet.resetProgress.title", isPresented: $isShowingResetConfirmation, titleVisibility: .visible) {
            Button("common.reset", role: .destructive) { studySet.resetLearningProgress() }
        } message: {
            Text("studySet.resetProgress.message")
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
                Label("studySet.action.cardStatistics", systemImage: "chart.bar.xaxis")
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
            Text("studySet.terms.section \(visibleCardCount)")
                .contentTransition(.numericText())
            Spacer(minLength: Spacing.xSmall)
            Picker("studySet.filter.label", selection: $cardFilter) {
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
                    .accessibilityLabel(isSelected ? String(localized: "common.selected", bundle: .appLanguage) : String(localized: "common.notSelected", bundle: .appLanguage))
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
        Button("common.delete", systemImage: "trash", role: .destructive) {
            withMotionAwareAnimation {
                modelContext.delete(card)
                studySet.markAsUpdated()
            }
        }
        Button("common.move", systemImage: "arrow.right.doc.on.clipboard") {
            activeSheet = .cardDestination(.move, [card])
        }
        .tint(.indigo)
        Button("common.edit", systemImage: "pencil") {
            activeSheet = .editCard(card)
        }
        .tint(.blue)
    }

    @ViewBuilder
    private func cardContextActions(for card: Flashcard) -> some View {
        Button("cardStatistics.title", systemImage: "chart.bar.xaxis") { activeSheet = .cardStatistics(card) }
        Button("common.edit", systemImage: "pencil") { activeSheet = .editCard(card) }
        Button(card.isStarred ? String(localized: "card.action.removeFromReview", bundle: .appLanguage) : String(localized: "card.action.addToReview", bundle: .appLanguage),
               systemImage: card.isStarred ? "star.slash" : "star") {
            card.isStarred.toggle()
        }
        Divider()
        Button("card.action.moveToStudySet", systemImage: "arrow.right.doc.on.clipboard") {
            activeSheet = .cardDestination(.move, [card])
        }
        Button("card.action.copyToStudySet", systemImage: "doc.on.doc") {
            activeSheet = .cardDestination(.copy, [card])
        }
        Button("cardSelection.action.selectMultiple", systemImage: "checkmark.circle") {
            withMotionAwareAnimation {
                isSelectingCards = true
                selectedCardIDs = [card.persistentModelID]
            }
        }
        Divider()
        Button("common.delete", systemImage: "trash", role: .destructive) {
            withMotionAwareAnimation {
                modelContext.delete(card)
                studySet.markAsUpdated()
            }
        }
    }

    private var selectionActionBar: some View {
        let hasSelection = !selectedCardIDs.isEmpty
        return VStack(spacing: Spacing.xSmall) {
            Text(hasSelection ? String(localized: "cardSelection.count \(selectedCardIDs.count)", bundle: .appLanguage) : String(localized: "cardSelection.hint", bundle: .appLanguage))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            HStack(spacing: Spacing.small) {
                selectionActionButton("common.move", systemImage: "arrow.right.doc.on.clipboard") {
                    activeSheet = .cardDestination(.move, selectedCards)
                }
                selectionActionButton("common.copy", systemImage: "doc.on.doc") {
                    activeSheet = .cardDestination(.copy, selectedCards)
                }
                selectionActionButton(areAllSelectedStarred ? "studySet.selection.unstar" : "review.title", systemImage: areAllSelectedStarred ? "star.slash" : "star") {
                    toggleStarOnSelection()
                }
                selectionActionButton("common.delete", systemImage: "trash", role: .destructive) {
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
                Button(selectedCardIDs.count == filteredCards.count ? String(localized: "common.deselectAll", bundle: .appLanguage) : String(localized: "common.selectAll", bundle: .appLanguage)) {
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
                Button("common.done", action: endSelection)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button("common.select", systemImage: "checkmark.circle") {
                    withMotionAwareAnimation { isSelectingCards = true }
                }
                .help("studySet.selection.description")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("card.action.add", systemImage: "plus") {
                    activeSheet = .newCard
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("studySet.action.statistics", systemImage: "chart.bar.xaxis") { activeSheet = .statistics }
                    Divider()
                    Button("studySet.action.editInfo", systemImage: "pencil") { activeSheet = .editInfo }
                    Button("studySet.action.moveToFolder", systemImage: "folder") { activeSheet = .moveToFolder }
                    Button("studySet.action.duplicate", systemImage: "plus.square.on.square") { duplicateStudySet() }
                    Divider()
                    Button("studySet.action.updateByImport", systemImage: "square.and.arrow.down") { activeSheet = .updateImport }
                    Button("studySet.action.export", systemImage: "square.and.arrow.up") { activeSheet = .export }
                    Divider()
                    Button("studySet.action.resetProgress", systemImage: "arrow.counterclockwise", role: .destructive) {
                        isShowingResetConfirmation = true
                    }
                } label: {
                    Label("common.options", systemImage: "ellipsis.circle")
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
            subtitles[.flashcards] = String(localized: "studySet.resume.flashcards \(resumePoint.cardNumber.formatted(.number.locale(.appLanguage))) \(resumePoint.totalCardCount.formatted(.number.locale(.appLanguage))) \(studySet.flashcardViewedCount.formatted(.number.locale(.appLanguage)))", bundle: .appLanguage)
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
