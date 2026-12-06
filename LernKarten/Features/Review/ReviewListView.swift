import SwiftData
import SwiftUI

/// The Review list: every starred card from every study set, studied together in any mode.
/// Starring a card anywhere in the app adds it here; un-starring removes it.
struct ReviewListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Flashcard> { $0.isStarred }) private var starredCards: [Flashcard]

    @State private var selectedStudyMode: StudyMode?
    /// Built when a mode is opened, so the mode keeps the same cards while it is open.
    @State private var studySource: StudySource?
    @State private var isSelecting = false
    @State private var selectedCardIDs: Set<PersistentIdentifier> = []
    @State private var activeSheet: ReviewSheet?
    @State private var hapticTrigger = HapticTrigger()

    var body: some View {
        let groups = cardGroups

        List {
            Section {
                headerView
            }

            if !groups.isEmpty {
                Section {
                    StudyModeGrid(subtitleOverrides: StudyModeResumeSummary.subtitles(for: .review(in: modelContext))) { mode in
                        StudySource.savePendingChanges(modelContext)
                        studySource = .review(in: modelContext)
                        selectedStudyMode = mode
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    Text("Chế độ học")
                }
            }

            ForEach(groups, id: \.studySet.persistentModelID) { group in
                Section {
                    ForEach(group.cards) { card in
                        cardRow(for: card)
                    }
                } header: {
                    Label(group.studySet.title, systemImage: "rectangle.stack")
                }
            }
        }
        .overlay {
            if groups.isEmpty {
                emptyView
            }
        }
        .navigationTitle("Ôn tập")
        .inlineNavigationTitleDisplay()
        .navigationDestination(item: $selectedStudyMode) { mode in
            StudyModeDestination(mode: mode, source: studySource ?? .review(in: modelContext))
        }
        .toolbar { toolbarContent }
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                selectionActionBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .cardStatistics(let card):
                CardStatisticsView(card: card)
            case .cardDestination(let operation, let cards):
                CardDestinationSheet(operation: operation, cardCount: cards.count, sourceStudySet: nil) { destination in
                    transfer(cards, operation: operation, to: destination)
                }
            }
        }
        .motionAwareAnimation(AppAnimation.standard, value: isSelecting)
        .hapticFeedback(hapticTrigger)
    }

    // MARK: - Content

    private struct CardGroup {
        let studySet: StudySet
        let cards: [Flashcard]
    }

    private var reviewCards: [Flashcard] {
        starredCards.filter { $0.studySet != nil }
    }

    private var cardGroups: [CardGroup] {
        let cardsBySet = Dictionary(grouping: reviewCards) { $0.studySet!.persistentModelID }
        return cardsBySet.values
            .compactMap { cards -> CardGroup? in
                guard let studySet = cards.first?.studySet else { return nil }
                return CardGroup(studySet: studySet, cards: cards.sorted { $0.position < $1.position })
            }
            .sorted { $0.studySet.title.localizedStandardCompare($1.studySet.title) == .orderedAscending }
    }

    private var headerView: some View {
        let cards = reviewCards
        let masteredCount = cards.filter { $0.learnStage == .mastered }.count
        let learningCount = cards.filter { $0.learnStage == .learning }.count
        return VStack(alignment: .leading, spacing: Spacing.small) {
            Label("Ôn tập", systemImage: "star.fill")
                .font(.title2.bold())
                .labelStyle(ReviewTitleLabelStyle())
            Text("Gắn sao cho thẻ bạn muốn ôn lại. Thẻ gắn sao từ mọi học phần được gom vào đây để học chung.")
                .foregroundStyle(.secondary)
            if !cards.isEmpty {
                Text("\(cards.count) thẻ · \(Set(cards.compactMap { $0.studySet?.persistentModelID }).count) học phần")
                    .font(.subheadline.weight(.medium))
                StudyProgressBar(
                    segments: [
                        .init(value: masteredCount, color: .green),
                        .init(value: learningCount, color: .orange),
                    ],
                    total: cards.count
                )
            }
        }
        .padding(.vertical, Spacing.xxSmall)
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Chưa có thẻ cần ôn", systemImage: "star")
        } description: {
            Text("Chạm vào ngôi sao ở một thẻ (trong danh sách thẻ hoặc khi học) để thêm thẻ đó vào Ôn tập.")
        }
    }

    // MARK: - Rows & selection

    @ViewBuilder
    private func cardRow(for card: Flashcard) -> some View {
        let isSelected = selectedCardIDs.contains(card.persistentModelID)
        HStack(spacing: Spacing.small) {
            if isSelecting {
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
            if isSelecting {
                toggleSelection(of: card)
            } else {
                activeSheet = .cardStatistics(card)
            }
        }
        .swipeActions(edge: .trailing) {
            if !isSelecting {
                Button("Bỏ khỏi Ôn tập", systemImage: "star.slash") {
                    withMotionAwareAnimation { card.isStarred = false }
                }
                .tint(.orange)
            }
        }
        .contextMenu {
            Button("Thống kê thẻ", systemImage: "chart.bar.xaxis") { activeSheet = .cardStatistics(card) }
            Button("Bỏ khỏi Ôn tập", systemImage: "star.slash") {
                withMotionAwareAnimation { card.isStarred = false }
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
                    isSelecting = true
                    selectedCardIDs = [card.persistentModelID]
                }
            }
        }
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.1) : nil)
    }

    private var selectionActionBar: some View {
        let hasSelection = !selectedCardIDs.isEmpty
        return VStack(spacing: Spacing.xSmall) {
            Text(hasSelection ? String(localized: "Đã chọn \(selectedCardIDs.count) thẻ", bundle: .appLanguage) : String(localized: "Chạm vào thẻ để chọn", bundle: .appLanguage))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            HStack(spacing: Spacing.small) {
                SelectionActionButton("Di chuyển", systemImage: "arrow.right.doc.on.clipboard") {
                    activeSheet = .cardDestination(.move, selectedCards)
                }
                SelectionActionButton("Sao chép", systemImage: "doc.on.doc") {
                    activeSheet = .cardDestination(.copy, selectedCards)
                }
                SelectionActionButton("Bỏ khỏi Ôn tập", systemImage: "star.slash", role: .destructive) {
                    unstarSelection()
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

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isSelecting {
            ToolbarItem(placement: .primaryAction) {
                let allIDs = Set(reviewCards.map(\.persistentModelID))
                Button(selectedCardIDs == allIDs ? String(localized: "Bỏ chọn tất cả", bundle: .appLanguage) : String(localized: "Chọn tất cả", bundle: .appLanguage)) {
                    withMotionAwareAnimation {
                        selectedCardIDs = selectedCardIDs == allIDs ? [] : allIDs
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Xong", action: endSelection)
            }
        } else if !reviewCards.isEmpty {
            ToolbarItem(placement: .primaryAction) {
                Button("Chọn", systemImage: "checkmark.circle") {
                    withMotionAwareAnimation { isSelecting = true }
                }
                .help("Chọn nhiều thẻ để bỏ khỏi Ôn tập, di chuyển hoặc sao chép")
            }
        }
    }

    private var selectedCards: [Flashcard] {
        cardGroups.flatMap(\.cards).filter { selectedCardIDs.contains($0.persistentModelID) }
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
            isSelecting = false
            selectedCardIDs = []
        }
    }

    private func unstarSelection() {
        withMotionAwareAnimation {
            selectedCards.forEach { $0.isStarred = false }
        }
        hapticTrigger.fire(.selection)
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
}

private enum ReviewSheet: Identifiable {
    case cardStatistics(Flashcard)
    case cardDestination(CardDestinationSheet.Operation, [Flashcard])

    var id: String {
        switch self {
        case .cardStatistics(let card): "stats-\(card.persistentModelID.hashValue)"
        case .cardDestination(let operation, let cards): "\(operation)-\(cards.map(\.persistentModelID.hashValue))"
        }
    }
}

/// Yellow star next to the title.
private struct ReviewTitleLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.xSmall) {
            configuration.icon.foregroundStyle(.yellow)
            configuration.title
        }
    }
}

/// Icon-over-title button used in the floating selection bars.
struct SelectionActionButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var role: ButtonRole?
    let action: () -> Void

    init(_ title: LocalizedStringKey, systemImage: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
    }

    var body: some View {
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
}
