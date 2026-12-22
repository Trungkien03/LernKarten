import SwiftData
import SwiftUI

/// Shows how much space LernKarten uses on this device and lets the user free it:
/// clear caches, trim activity history, remove empty items and delete large study sets.
struct StorageManagementView: View {
    private static let trimmableHistoryDays = 90

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudySet.title) private var studySets: [StudySet]
    @Query private var folders: [StudyFolder]
    @Query private var cards: [Flashcard]
    @Query private var activityLogs: [StudyActivityLog]

    @State private var usage: StorageUsage?
    @State private var memoryFootprint: Int64?
    @State private var folderPendingDeletion: StudyFolder?
    @State private var pendingAction: StorageAction?
    @State private var studySetPendingDeletion: StudySet?
    @State private var resultMessage: String?
    @State private var hapticTrigger = HapticTrigger()

    var body: some View {
        Form {
            usageSection
            contentSection
            cleanupSection
            foldersSection
            largestStudySetsSection
        }
        .formStyle(.grouped)
        .navigationTitle("storage.title")
        .inlineNavigationTitleDisplay()
        .task { await refreshUsage() }
        .refreshable { await refreshUsage() }
        .hapticFeedback(hapticTrigger)
        .confirmationDialog(
            pendingAction?.confirmationTitle ?? "",
            isPresented: isShowingActionConfirmation,
            titleVisibility: .visible,
            presenting: pendingAction
        ) { action in
            Button(action.confirmationButtonTitle, role: .destructive) { perform(action) }
        } message: { action in
            Text(action.confirmationMessage)
        }
        .confirmationDialog(
            String(localized: "storage.deleteStudySet.title \(studySetPendingDeletion?.title ?? "")", bundle: .appLanguage),
            isPresented: isShowingStudySetDeletion,
            titleVisibility: .visible,
            presenting: studySetPendingDeletion
        ) { studySet in
            Button("studySet.action.delete", role: .destructive) { delete(studySet) }
        } message: { studySet in
            Text("storage.deleteStudySet.message \(studySet.cardList.count)")
        }
        .confirmationDialog(
            String(localized: "storage.deleteFolder.title \(folderPendingDeletion?.name ?? "")", bundle: .appLanguage),
            isPresented: isShowingFolderDeletion,
            titleVisibility: .visible,
            presenting: folderPendingDeletion
        ) { folder in
            Button("storage.deleteFolder.keepStudySets") { delete(folder, includingContents: false) }
            Button("storage.deleteFolder.withStudySets \(folder.totalStudySetCount)", role: .destructive) { delete(folder, includingContents: true) }
        } message: { _ in
            Text("storage.deleteFolder.message")
        }
        .alert("common.finished", isPresented: isShowingResult) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(resultMessage ?? "")
        }
    }

    // MARK: - Sections

    private var usageSection: some View {
        Section {
            if let usage {
                StorageUsageBar(usage: usage)
                    .padding(.vertical, Spacing.xxSmall)
                LabeledContent("storage.usage.database", value: byteText(usage.databaseBytes))
                LabeledContent("storage.usage.cache", value: byteText(usage.cacheBytes))
                LabeledContent("storage.usage.temporaryFiles", value: byteText(usage.temporaryBytes))
                LabeledContent("storage.usage.total") {
                    Text(byteText(usage.totalBytes)).fontWeight(.semibold)
                }
                if let memoryFootprint {
                    LabeledContent("storage.usage.memory", value: byteText(memoryFootprint))
                }
            } else {
                HStack {
                    ProgressView()
                    Text("storage.usage.calculating").foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("storage.usage.section")
        } footer: {
            Text("storage.usage.footer")
        }
    }

    private var contentSection: some View {
        Section("storage.data.section") {
            LabeledContent("library.folders", value: "\(folders.count)")
            LabeledContent("library.studySets", value: "\(studySets.count)")
            LabeledContent("storage.data.cards", value: "\(cards.count)")
            LabeledContent("storage.data.activityDays", value: "\(Set(activityLogs.map(\.day)).count)")
        }
    }

    private var cleanupSection: some View {
        Section {
            Button("storage.clearCache.action", systemImage: "sparkles") { clearCaches() }
                .disabled((usage?.disposableBytes ?? 0) == 0)
            Button("storage.deleteOldHistory.action \(Self.trimmableHistoryDays)", systemImage: "calendar.badge.minus") {
                pendingAction = .trimHistory(days: Self.trimmableHistoryDays)
            }
            Button("storage.deleteEmpty.action", systemImage: "tray") {
                pendingAction = .deleteEmptyItems
            }
            Button("storage.forgetPositions.action", systemImage: "bookmark.slash") {
                pendingAction = .forgetFlashcardPositions
            }
            Button("storage.forgetSessions.action", systemImage: "arrow.uturn.backward.circle") {
                pendingAction = .forgetUnfinishedSessions
            }
            Button("storage.deleteHistory.action", systemImage: "chart.bar.xaxis", role: .destructive) {
                pendingAction = .deleteAllHistory
            }
        } header: {
            Text("storage.cleanup.section")
        } footer: {
            Text("storage.cleanup.footer")
        }
    }

    private var rootFolders: [StudyFolder] {
        folders.filter { $0.parent == nil }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var foldersSection: some View {
        Section {
            ForEach(rootFolders) { folder in
                let folderSets = folder.allStudySets
                HStack {
                    Label {
                        VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                            Text(folder.name).lineLimit(1)
                            Text("storage.folder.summary \(folderSets.count) \(folderSets.map(\.cardList.count).reduce(0, +)) \(byteText(folderSets.map(Self.estimatedSize(of:)).reduce(0, +)))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "folder.fill").foregroundStyle(.tint)
                    }
                    Spacer(minLength: Spacing.xSmall)
                    Button("common.delete", systemImage: "trash", role: .destructive) {
                        folderPendingDeletion = folder
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }
            let looseSets = studySets.filter { $0.folder == nil }
            if !looseSets.isEmpty {
                Label {
                    VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                        Text("storage.folder.none")
                        Text("storage.folder.summary \(looseSets.count) \(looseSets.map(\.cardList.count).reduce(0, +)) \(byteText(looseSets.map(Self.estimatedSize(of:)).reduce(0, +)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "tray").foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("storage.folders.section")
        }
    }

    private var largestStudySetsSection: some View {
        Section {
            ForEach(studySetsBySize) { studySet in
                HStack {
                    VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                        Text(studySet.title).lineLimit(1)
                        Text("storage.studySet.summary \(studySet.cardList.count) \(byteText(Self.estimatedSize(of: studySet)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: Spacing.xSmall)
                    Button("common.delete", systemImage: "trash", role: .destructive) {
                        studySetPendingDeletion = studySet
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }
        } header: {
            Text("storage.largestSets.section")
        } footer: {
            Text("storage.sizes.footer")
        }
    }

    // MARK: - Actions

    private var studySetsBySize: [StudySet] {
        studySets.sorted { $0.cardList.count > $1.cardList.count }
    }

    private func clearCaches() {
        Task {
            let freedBytes = await StorageInspector.clearCaches()
            hapticTrigger.fire(.success)
            resultMessage = String(localized: "storage.clearCache.finished \(byteText(freedBytes))", bundle: .appLanguage)
            await refreshUsage()
        }
    }

    private func perform(_ action: StorageAction) {
        switch action {
        case .trimHistory(let days):
            let removedCount = LibraryOrganizer.deleteActivityHistory(olderThanDays: days, in: modelContext)
            resultMessage = String(localized: "storage.deleteHistory.finished \(removedCount)", bundle: .appLanguage)
        case .deleteAllHistory:
            let removedCount = LibraryOrganizer.deleteActivityHistory(olderThanDays: nil, in: modelContext)
            resultMessage = String(localized: "storage.deleteHistory.finished \(removedCount)", bundle: .appLanguage)
        case .deleteEmptyItems:
            let removedCount = LibraryOrganizer.deleteEmptyItems(in: modelContext)
            resultMessage = String(localized: "storage.deleteEmpty.finished \(removedCount)", bundle: .appLanguage)
        case .forgetFlashcardPositions:
            studySets.forEach { $0.resetFlashcardMemory() }
            resultMessage = String(localized: "storage.forgetPositions.finished", bundle: .appLanguage)
        case .forgetUnfinishedSessions:
            StudyResumeStore.clearAll()
            resultMessage = String(localized: "storage.forgetSessions.finished", bundle: .appLanguage)
        }
        try? modelContext.save()
        hapticTrigger.fire(.success)
        Task { await refreshUsage() }
    }

    private func delete(_ studySet: StudySet) {
        withMotionAwareAnimation { modelContext.delete(studySet) }
        try? modelContext.save()
        hapticTrigger.fire(.success)
        Task { await refreshUsage() }
    }

    private func delete(_ folder: StudyFolder, includingContents: Bool) {
        withMotionAwareAnimation {
            if includingContents {
                LibraryOrganizer.deleteFolderAndContents(folder, context: modelContext)
            } else {
                LibraryOrganizer.deleteFolder(folder, context: modelContext)
            }
        }
        try? modelContext.save()
        hapticTrigger.fire(.success)
        Task { await refreshUsage() }
    }

    private func refreshUsage() async {
        usage = await StorageInspector.usage(of: modelContext.container)
        memoryFootprint = StorageInspector.memoryFootprint()
    }

    private func byteText(_ bytes: Int64) -> String {
        bytes.formatted(.byteCount(style: .file).locale(.appLanguage))
    }

    /// Text size of the cards plus a small per-card overhead for progress fields and indexes.
    static func estimatedSize(of studySet: StudySet) -> Int64 {
        let perCardOverhead = 200
        return Int64(studySet.cardList.reduce(0) { total, card in
            total + card.term.utf8.count + card.definition.utf8.count + perCardOverhead
        })
    }

    private var isShowingActionConfirmation: Binding<Bool> {
        Binding(get: { pendingAction != nil }, set: { if !$0 { pendingAction = nil } })
    }

    private var isShowingStudySetDeletion: Binding<Bool> {
        Binding(get: { studySetPendingDeletion != nil }, set: { if !$0 { studySetPendingDeletion = nil } })
    }

    private var isShowingFolderDeletion: Binding<Bool> {
        Binding(get: { folderPendingDeletion != nil }, set: { if !$0 { folderPendingDeletion = nil } })
    }

    private var isShowingResult: Binding<Bool> {
        Binding(get: { resultMessage != nil }, set: { if !$0 { resultMessage = nil } })
    }
}

private enum StorageAction: Identifiable {
    case trimHistory(days: Int)
    case deleteAllHistory
    case deleteEmptyItems
    case forgetFlashcardPositions
    case forgetUnfinishedSessions

    var id: String { confirmationTitle }

    var confirmationTitle: String {
        switch self {
        case .trimHistory(let days): String(localized: "storage.deleteOldHistory.title \(days)", bundle: .appLanguage)
        case .deleteAllHistory: String(localized: "storage.deleteHistory.title", bundle: .appLanguage)
        case .deleteEmptyItems: String(localized: "storage.deleteEmpty.title", bundle: .appLanguage)
        case .forgetFlashcardPositions: String(localized: "storage.forgetPositions.title", bundle: .appLanguage)
        case .forgetUnfinishedSessions: String(localized: "storage.forgetSessions.title", bundle: .appLanguage)
        }
    }

    var confirmationButtonTitle: String {
        switch self {
        case .forgetFlashcardPositions, .forgetUnfinishedSessions: String(localized: "storage.forgetPositions.confirm", bundle: .appLanguage)
        default: String(localized: "common.delete", bundle: .appLanguage)
        }
    }

    var confirmationMessage: String {
        switch self {
        case .trimHistory, .deleteAllHistory:
            String(localized: "storage.deleteHistory.message", bundle: .appLanguage)
        case .deleteEmptyItems:
            String(localized: "storage.deleteEmpty.message", bundle: .appLanguage)
        case .forgetFlashcardPositions:
            String(localized: "storage.forgetPositions.message", bundle: .appLanguage)
        case .forgetUnfinishedSessions:
            String(localized: "storage.forgetSessions.message", bundle: .appLanguage)
        }
    }
}

/// Stacked bar: database vs. cache vs. temporary files.
private struct StorageUsageBar: View {
    let usage: StorageUsage

    var body: some View {
        let total = max(usage.totalBytes, 1)
        GeometryReader { geometry in
            HStack(spacing: 2) {
                segment(usage.databaseBytes, of: total, width: geometry.size.width, color: .blue)
                segment(usage.cacheBytes, of: total, width: geometry.size.width, color: .orange)
                segment(usage.temporaryBytes, of: total, width: geometry.size.width, color: .gray)
                Spacer(minLength: 0)
            }
        }
        .frame(height: 12)
        .background(Color.secondary.opacity(0.15), in: Capsule())
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    private func segment(_ bytes: Int64, of total: Int64, width: CGFloat, color: Color) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: bytes > 0 ? max(width * CGFloat(bytes) / CGFloat(total), 3) : 0)
    }
}
