import SwiftData
import SwiftUI

/// Sidebar (library) + detail (selected study set).
/// Shows both columns on iPad, Mac and large foldable screens; collapses to a stack on iPhone.
struct AppRootView: View {
    @State private var selectedStudySet: StudySet?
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
                    "Chọn một học phần",
                    systemImage: "rectangle.on.rectangle.angled",
                    description: Text("Chọn học phần ở thanh bên hoặc nhập dữ liệu mới.")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: studySets.first?.persistentModelID, initial: true) {
            selectMostRecentSetIfDetailIsEmpty()
        }
        #if os(macOS)
        .frame(minWidth: 760, minHeight: 540)
        #endif
    }
}

extension AppRootView {
    /// On iPad, Mac and unfolded screens the detail column is always visible,
    /// so open the most recent set instead of showing an empty placeholder.
    private func selectMostRecentSetIfDetailIsEmpty() {
        guard isShowingBothColumns, selectedStudySet == nil else { return }
        selectedStudySet = studySets.first
    }
}

#Preview {
    AppRootView()
        .modelContainer(ModelContainerFactory.preview)
}
