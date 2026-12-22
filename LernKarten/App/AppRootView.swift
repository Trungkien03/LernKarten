import CoreData
import SwiftData
import SwiftUI

/// Two tabs — flashcards and pages — each with a sidebar (library) + detail (selected item).
/// Shows both columns on iPad, Mac and large foldable screens; collapses to a stack on iPhone.
struct AppRootView: View {
    /// Selection of the flashcard library.
    @State private var selection: SidebarItem?
    /// Selection of the page library.
    @State private var pageSelection: SidebarItem?
    @AppStorage(AppSettings.Keys.sidebarSection) private var sidebarSection = SidebarSection.studySets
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
        // One tab per library (bottom tab bar on iPhone); each tab keeps its own sidebar and detail column.
        TabView(selection: $sidebarSection) {
            studySetsSplitView
                .tabItem { Label(SidebarSection.studySets.title, systemImage: SidebarSection.studySets.systemImage) }
                .tag(SidebarSection.studySets)
            pagesSplitView
                .tabItem { Label(SidebarSection.pages.title, systemImage: SidebarSection.pages.systemImage) }
                .tag(SidebarSection.pages)
        }
        #if DEBUG
        .onAppear {
            if ScreenshotDemoData.screen?.needsStudySet == true {
                selection = ScreenshotDemoData.featuredStudySet(in: modelContext).map(SidebarItem.studySet)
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
    private var studySetsSplitView: some View {
        NavigationSplitView {
            LibraryView(selection: $selection)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
        } detail: {
            switch selection {
            case .studySet(let selectedStudySet):
                NavigationStack {
                    StudySetDetailView(studySet: selectedStudySet)
                        .hidingTabBarWhenCompact()
                }
                .id(selectedStudySet.persistentModelID)
            case .review:
                NavigationStack {
                    ReviewListView()
                        .hidingTabBarWhenCompact()
                }
                .id("review")
            case .page, nil:
                ContentUnavailableView(
                    String(localized: "sidebar.studySetPlaceholder.title", bundle: .appLanguage),
                    systemImage: "rectangle.on.rectangle.angled",
                    description: Text("sidebar.studySetPlaceholder.message")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var pagesSplitView: some View {
        NavigationSplitView {
            PagesLibraryView(selection: $pageSelection)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
        } detail: {
            if case .page(let selectedPage) = pageSelection {
                NavigationStack {
                    PageEditorView(page: selectedPage, onOpen: open)
                        .hidingTabBarWhenCompact()
                }
                .id(selectedPage.persistentModelID)
            } else {
                ContentUnavailableView(
                    String(localized: "sidebar.pagePlaceholder.title", bundle: .appLanguage),
                    systemImage: "doc.text",
                    description: Text("sidebar.pagePlaceholder.message")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    /// A page asked to open a sub-page or its linked study set.
    private func open(_ item: SidebarItem) {
        switch item {
        case .page:
            pageSelection = item
        case .studySet, .review:
            sidebarSection = .studySets
            selection = item
        }
    }

    /// On iPad, Mac and unfolded screens the detail column is always visible,
    /// so open the most recent set instead of showing an empty placeholder.
    private func mergeSyncedDuplicates() {
        guard StudySetDeduplicator.mergeDuplicates(in: modelContext) > 0 else { return }
        // The selected set may have been the duplicate that was merged away.
        if let selectedStudySet = selection?.studySet, selectedStudySet.modelContext == nil || selectedStudySet.isDeleted {
            selection = nil
        }
        selectMostRecentSetIfDetailIsEmpty()
    }

    private func selectMostRecentSetIfDetailIsEmpty() {
        guard isShowingBothColumns, selection == nil else { return }
        selection = studySets.first.map(SidebarItem.studySet)
    }
}

#Preview {
    AppRootView()
        .modelContainer(ModelContainerFactory.preview)
}

private extension View {
    /// On iPhone a detail screen is pushed over the library: hide the tab bar there,
    /// so it doesn't cover the keyboard bar or the study controls.
    @ViewBuilder
    func hidingTabBarWhenCompact() -> some View {
        #if os(iOS)
        modifier(CompactTabBarHider())
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct CompactTabBarHider: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        content.toolbar(horizontalSizeClass == .compact ? .hidden : .automatic, for: .tabBar)
    }
}
#endif
