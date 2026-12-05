import CoreData
import SwiftData
import SwiftUI

/// Sidebar (library) + detail (selected study set).
/// Shows both columns on iPad, Mac and large foldable screens; collapses to a stack on iPhone.
struct AppRootView: View {
    @State private var selectedStudySet: StudySet?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \StudySet.updatedAt, order: .reverse) private var studySets: [StudySet]

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var isShowingBothColumns: Bool { horizontalSizeClass == .regular }
    #else
    private let isShowingBothColumns = true
    #endif

    var body: some View {
        NavigationSplitView {
            LibraryView(selectedStudySet: $selectedStudySet)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
        } detail: {
            if let selectedStudySet {
                NavigationStack {
                    StudySetDetailView(studySet: selectedStudySet)
                }
                .id(selectedStudySet.persistentModelID)
            } else {
                ContentUnavailableView(
                    String(localized: "Chọn một học phần", bundle: .appLanguage),
                    systemImage: "rectangle.on.rectangle.angled",
                    description: Text("Chọn học phần ở thanh bên hoặc nhập dữ liệu mới.")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        #if DEBUG
        .onAppear {
            if ScreenshotDemoData.screen?.needsStudySet == true {
                selectedStudySet = ScreenshotDemoData.featuredStudySet(in: modelContext)
            }
        }
        #endif
        .onChange(of: studySets.first?.persistentModelID, initial: true) {
            selectMostRecentSetIfDetailIsEmpty()
        }
        // iCloud may deliver the other device's copy of the sample set: merge it right away.
        .onChange(of: studySets.count, initial: true) {
            mergeSyncedDuplicates()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active { mergeSyncedDuplicates() }
        }
        // Fires whenever iCloud imports changes (including cards that arrive after their set).
        .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange).receive(on: RunLoop.main)) { _ in
            mergeSyncedDuplicates()
        }
        #if os(macOS)
        .frame(minWidth: 760, minHeight: 540)
        #endif
    }
}

extension AppRootView {
    /// On iPad, Mac and unfolded screens the detail column is always visible,
    /// so open the most recent set instead of showing an empty placeholder.
    private func mergeSyncedDuplicates() {
        guard StudySetDeduplicator.mergeDuplicates(in: modelContext) > 0 else { return }
        // The selected set may have been the duplicate that was merged away.
        if selectedStudySet?.modelContext == nil || selectedStudySet?.isDeleted == true {
            selectedStudySet = nil
        }
        selectMostRecentSetIfDetailIsEmpty()
    }

    private func selectMostRecentSetIfDetailIsEmpty() {
        guard isShowingBothColumns, selectedStudySet == nil else { return }
        selectedStudySet = studySets.first
    }
}

#Preview {
    AppRootView()
        .modelContainer(ModelContainerFactory.preview)
}
