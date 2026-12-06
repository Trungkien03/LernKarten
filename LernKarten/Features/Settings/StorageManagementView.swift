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
        .navigationTitle("Dung lượng & dữ liệu")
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
            String(localized: "Xóa học phần \"\(studySetPendingDeletion?.title ?? "")\"?", bundle: .appLanguage),
            isPresented: isShowingStudySetDeletion,
            titleVisibility: .visible,
            presenting: studySetPendingDeletion
        ) { studySet in
            Button("Xóa học phần", role: .destructive) { delete(studySet) }
        } message: { studySet in
            Text("\(studySet.cardList.count) thẻ và tiến độ học sẽ bị xóa trên mọi thiết bị dùng chung iCloud.")
        }
        .confirmationDialog(
            String(localized: "Xóa thư mục \"\(folderPendingDeletion?.name ?? "")\"?", bundle: .appLanguage),
            isPresented: isShowingFolderDeletion,
            titleVisibility: .visible,
            presenting: folderPendingDeletion
        ) { folder in
            Button("Chỉ xóa thư mục, giữ học phần") { delete(folder, includingContents: false) }
            Button("Xóa thư mục và \(folder.totalStudySetCount) học phần", role: .destructive) { delete(folder, includingContents: true) }
        } message: { _ in
            Text("Nếu giữ học phần, chúng sẽ được chuyển ra thư mục cha. Thay đổi được đồng bộ qua iCloud.")
        }
        .alert("Hoàn tất", isPresented: isShowingResult) {
            Button("OK", role: .cancel) {}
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
                LabeledContent("Cơ sở dữ liệu", value: byteText(usage.databaseBytes))
                LabeledContent("Bộ nhớ đệm", value: byteText(usage.cacheBytes))
                LabeledContent("Tệp tạm", value: byteText(usage.temporaryBytes))
                LabeledContent("Tổng cộng") {
                    Text(byteText(usage.totalBytes)).fontWeight(.semibold)
                }
                if let memoryFootprint {
                    LabeledContent("RAM đang dùng", value: byteText(memoryFootprint))
                }
            } else {
                HStack {
                    ProgressView()
                    Text("Đang tính dung lượng…").foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Dung lượng trên thiết bị này")
        } footer: {
            Text("Cơ sở dữ liệu chứa học phần, thẻ và tiến độ học. Bộ nhớ đệm và tệp tạm có thể xóa an toàn bất cứ lúc nào. RAM do hệ điều hành quản lý và được giải phóng khi bạn đóng các màn hình học.")
        }
    }

    private var contentSection: some View {
        Section("Dữ liệu đã lưu") {
            LabeledContent("Thư mục", value: "\(folders.count)")
            LabeledContent("Học phần", value: "\(studySets.count)")
            LabeledContent("Thẻ", value: "\(cards.count)")
            LabeledContent("Ngày có lịch sử hoạt động", value: "\(Set(activityLogs.map(\.day)).count)")
        }
    }

    private var cleanupSection: some View {
        Section {
            Button("Xóa bộ nhớ đệm", systemImage: "sparkles") { clearCaches() }
                .disabled((usage?.disposableBytes ?? 0) == 0)
            Button("Xóa lịch sử hoạt động cũ hơn \(Self.trimmableHistoryDays) ngày", systemImage: "calendar.badge.minus") {
                pendingAction = .trimHistory(days: Self.trimmableHistoryDays)
            }
            Button("Xóa học phần và thư mục trống", systemImage: "tray") {
                pendingAction = .deleteEmptyItems
            }
            Button("Quên vị trí đã lưu của Thẻ ghi nhớ", systemImage: "bookmark.slash") {
                pendingAction = .forgetFlashcardPositions
            }
            Button("Quên các phiên học dở", systemImage: "arrow.uturn.backward.circle") {
                pendingAction = .forgetUnfinishedSessions
            }
            Button("Xóa toàn bộ lịch sử hoạt động", systemImage: "chart.bar.xaxis", role: .destructive) {
                pendingAction = .deleteAllHistory
            }
        } header: {
            Text("Dọn dẹp")
        } footer: {
            Text("Lịch sử hoạt động chỉ dùng cho biểu đồ Thống kê; số liệu lưu trên từng thẻ không bị ảnh hưởng. Thay đổi được đồng bộ qua iCloud.")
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
                            Text("\(folderSets.count) học phần · \(folderSets.map(\.cardList.count).reduce(0, +)) thẻ · ≈ \(byteText(folderSets.map(Self.estimatedSize(of:)).reduce(0, +)))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "folder.fill").foregroundStyle(.tint)
                    }
                    Spacer(minLength: Spacing.xSmall)
                    Button("Xóa", systemImage: "trash", role: .destructive) {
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
                        Text("Không thuộc thư mục nào")
                        Text("\(looseSets.count) học phần · \(looseSets.map(\.cardList.count).reduce(0, +)) thẻ · ≈ \(byteText(looseSets.map(Self.estimatedSize(of:)).reduce(0, +)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "tray").foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Theo thư mục")
        }
    }

    private var largestStudySetsSection: some View {
        Section {
            ForEach(studySetsBySize) { studySet in
                HStack {
                    VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                        Text(studySet.title).lineLimit(1)
                        Text("\(studySet.cardList.count) thẻ · ≈ \(byteText(Self.estimatedSize(of: studySet)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: Spacing.xSmall)
                    Button("Xóa", systemImage: "trash", role: .destructive) {
                        studySetPendingDeletion = studySet
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }
        } header: {
            Text("Học phần lớn nhất")
        } footer: {
            Text("Dung lượng ước tính dựa trên nội dung thẻ.")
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
            resultMessage = String(localized: "Đã giải phóng \(byteText(freedBytes)).", bundle: .appLanguage)
            await refreshUsage()
        }
    }

    private func perform(_ action: StorageAction) {
        switch action {
        case .trimHistory(let days):
            let removedCount = LibraryOrganizer.deleteActivityHistory(olderThanDays: days, in: modelContext)
            resultMessage = String(localized: "Đã xóa \(removedCount) mục lịch sử.", bundle: .appLanguage)
        case .deleteAllHistory:
            let removedCount = LibraryOrganizer.deleteActivityHistory(olderThanDays: nil, in: modelContext)
            resultMessage = String(localized: "Đã xóa \(removedCount) mục lịch sử.", bundle: .appLanguage)
        case .deleteEmptyItems:
            let removedCount = LibraryOrganizer.deleteEmptyItems(in: modelContext)
            resultMessage = String(localized: "Đã xóa \(removedCount) mục trống.", bundle: .appLanguage)
        case .forgetFlashcardPositions:
            studySets.forEach { $0.resetFlashcardMemory() }
            resultMessage = String(localized: "Thẻ ghi nhớ của mọi học phần sẽ bắt đầu lại từ thẻ đầu tiên.", bundle: .appLanguage)
        case .forgetUnfinishedSessions:
            StudyResumeStore.clearAll()
            resultMessage = String(localized: "Học, Viết chính tả, Ghép thẻ và Kiểm tra sẽ bắt đầu phiên mới ở lần tới.", bundle: .appLanguage)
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
        case .trimHistory(let days): String(localized: "Xóa lịch sử cũ hơn \(days) ngày?", bundle: .appLanguage)
        case .deleteAllHistory: String(localized: "Xóa toàn bộ lịch sử hoạt động?", bundle: .appLanguage)
        case .deleteEmptyItems: String(localized: "Xóa học phần và thư mục trống?", bundle: .appLanguage)
        case .forgetFlashcardPositions: String(localized: "Quên vị trí đã lưu của Thẻ ghi nhớ?", bundle: .appLanguage)
        case .forgetUnfinishedSessions: String(localized: "Quên các phiên học dở?", bundle: .appLanguage)
        }
    }

    var confirmationButtonTitle: String {
        switch self {
        case .forgetFlashcardPositions, .forgetUnfinishedSessions: String(localized: "Quên vị trí", bundle: .appLanguage)
        default: String(localized: "Xóa", bundle: .appLanguage)
        }
    }

    var confirmationMessage: String {
        switch self {
        case .trimHistory, .deleteAllHistory:
            String(localized: "Biểu đồ hoạt động và chuỗi ngày học sẽ mất dữ liệu của những ngày này. Không thể hoàn tác.", bundle: .appLanguage)
        case .deleteEmptyItems:
            String(localized: "Chỉ xóa học phần không có thẻ nào và thư mục không chứa gì.", bundle: .appLanguage)
        case .forgetFlashcardPositions:
            String(localized: "Lần tới, Thẻ ghi nhớ của mọi học phần sẽ bắt đầu từ thẻ đầu tiên. Tiến độ học không bị ảnh hưởng.", bundle: .appLanguage)
        case .forgetUnfinishedSessions:
            String(localized: "Vòng Học, lượt Viết chính tả, lượt Ghép thẻ và bài Kiểm tra đang làm dở trên thiết bị này sẽ bị bỏ. Tiến độ từng thẻ không bị ảnh hưởng.", bundle: .appLanguage)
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
