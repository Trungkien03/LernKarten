import SwiftData
import SwiftUI

/// A page: icon, title, linked study set, its blocks and its sub-pages.
struct PageEditorView: View {
    @Bindable var page: NotePage
    /// Opens a sidebar item (a sub-page or the linked study set).
    let onOpen: (SidebarItem) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    /// Created when the page appears, not in `init`, so view updates never create state.
    @State private var controller: PageEditorController?
    @State private var activeSheet: PageEditorSheet?
    @State private var isShowingIconPicker = false
    @State private var hapticTrigger = HapticTrigger()
    @FocusState private var isTitleFocused: Bool

    var body: some View {
        Group {
            if page.modelContext == nil || page.isDeleted {
                ContentUnavailableView("page.deleted.title", systemImage: "doc.text")
            } else if let controller {
                editor(controller)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if controller == nil { controller = PageEditorController(page: page) }
        }
        .onDisappear { controller?.save() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active { controller?.save() }
        }
        .hapticFeedback(hapticTrigger)
    }

    private func editor(_ controller: PageEditorController) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                // Lazy, so a long page only builds the text views on screen.
                LazyVStack(alignment: .leading, spacing: 0) {
                    header(controller)
                    blocks(controller)
                    bottomTapArea(controller)
                    subpages
                }
                .padding(.horizontal, Spacing.medium)
                .padding(.vertical, Spacing.large)
                .frame(maxWidth: ContentWidth.reading)
                .frame(maxWidth: .infinity)
            }
            // The cursor may move to a block that isn't built yet (arrow keys, Return at the bottom).
            .onChange(of: controller.focusRequest?.blockID) { _, id in
                guard let id else { return }
                proxy.scrollTo(id)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(page.displayTitle)
        .inlineNavigationTitleDisplay()
        .toolbar { toolbarContent(controller) }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(sheet, controller: controller)
        }
    }

    // MARK: - Header

    private func header(_ controller: PageEditorController) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            if let path = page.locationPath {
                Text(path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Button {
                isShowingIconPicker = true
            } label: {
                if page.icon.isEmpty {
                    Label("page.action.addIcon", systemImage: "face.smiling")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text(page.icon)
                        .font(.system(size: 52))
                }
            }
            .buttonStyle(.plain)
            .popover(isPresented: $isShowingIconPicker) {
                PageIconPicker(icon: $page.icon)
            }
            TextField("page.untitled", text: $page.title, axis: .vertical)
                .font(.largeTitle.bold())
                .textFieldStyle(.plain)
                .focused($isTitleFocused)
                .onChange(of: page.title) { _, newTitle in
                    // Return in the title jumps to the first block.
                    if newTitle.contains(where: \.isNewline) {
                        page.title = newTitle.filter { !$0.isNewline }
                        if let first = controller.document.visibleBlocks.first(where: { $0.kind.hasText }) {
                            isTitleFocused = false
                            // Let the title field give up the keyboard first.
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                controller.focus(first.id, offset: 0)
                            }
                        }
                    }
                    controller.titleDidChange()
                }
            if let studySet = page.linkedStudySet {
                Button {
                    onOpen(.studySet(studySet))
                } label: {
                    Label(studySet.title, systemImage: "rectangle.stack")
                        .font(.callout)
                        .padding(.horizontal, Spacing.small)
                        .padding(.vertical, Spacing.xxSmall)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .accessibilityHint(Text("page.action.openLinkedStudySet"))
            }
        }
        .padding(.bottom, Spacing.medium)
    }

    // MARK: - Blocks

    private func blocks(_ controller: PageEditorController) -> some View {
        let document = controller.document
        let isOnlyBlock = document.blocks.count == 1
        let focusedBlockID = controller.focusedBlockID
        let focusRequest = controller.focusRequest
        return ForEach(document.visibleRows) { row in
            BlockRowView(
                block: row.block,
                listNumber: row.listNumber,
                isFocused: focusedBlockID == row.id,
                focusRequest: focusRequest?.blockID == row.id ? focusRequest : nil,
                hasChildren: row.hasChildren,
                controller: controller,
                actions: BlockRowActions(makeCards: { id in
                    activeSheet = .makeCards(PageCardExtractor.blocksForCards(around: id, in: controller.document))
                }),
                isOnlyBlock: isOnlyBlock
            )
            // Rows whose block didn't change are not rebuilt while typing elsewhere.
            .equatable()
            // The block handles hang into the left margin.
            .padding(.leading, -20)
        }
    }

    private func bottomTapArea(_ controller: PageEditorController) -> some View {
        Color.clear
            .frame(maxWidth: .infinity, minHeight: 80)
            .contentShape(Rectangle())
            .onTapGesture { controller.focusEndOfPage() }
            .accessibilityElement()
            .accessibilityLabel(Text("page.action.addBlock"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { controller.focusEndOfPage() }
    }

    @ViewBuilder
    private var subpages: some View {
        let children = page.sortedChildPages
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            if !children.isEmpty {
                Text("page.subpages")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                ForEach(children) { child in
                    Button {
                        onOpen(.page(child))
                    } label: {
                        PageRowLabel(page: child)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Button("page.action.newSubpage", systemImage: "doc.badge.plus", action: createSubpage)
                .buttonStyle(.borderless)
                .font(.callout)
        }
        .padding(.top, Spacing.medium)
    }

    private func createSubpage() {
        controller?.save()
        let child = LibraryOrganizer.createPage(in: .page(page), context: modelContext)
        hapticTrigger.fire(.success)
        onOpen(.page(child))
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private func toolbarContent(_ controller: PageEditorController) -> some ToolbarContent {
        #if os(macOS)
        ToolbarItemGroup(placement: .primaryAction) {
            if let id = controller.focusedBlockID {
                BlockKindMenu(controller: controller, blockID: id) {
                    Label("block.action.turnInto", systemImage: "textformat")
                }
            }
            ControlGroup {
                ForEach(InlineStyle.allCases, id: \.self) { style in
                    Button(style.title, systemImage: style.systemImage) { controller.toggle(style) }
                }
            }
            .disabled(controller.focusedBlockID == nil)
        }
        #endif
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("page.action.newSubpage", systemImage: "doc.badge.plus", action: createSubpage)
                Button(page.linkedStudySet == nil ? String(localized: "page.action.linkStudySet", bundle: .appLanguage) : String(localized: "page.action.changeLinkedStudySet", bundle: .appLanguage), systemImage: "link") {
                    activeSheet = .linkStudySet
                }
                Button("page.action.makeCards", systemImage: "rectangle.stack.badge.plus") {
                    controller.save()
                    activeSheet = .makeCards(controller.document.blocks)
                }
                Button("editor.reorderBlocks", systemImage: "arrow.up.arrow.down") {
                    activeSheet = .reorder
                }
                ShareLink(item: "# \(page.displayTitle)\n\n" + controller.document.markdown) {
                    Label("page.action.shareMarkdown", systemImage: "square.and.arrow.up")
                }
            } label: {
                Label("page.options", systemImage: "ellipsis.circle")
            }
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: PageEditorSheet, controller: PageEditorController) -> some View {
        switch sheet {
        case .linkStudySet:
            StudySetLinkSheet(page: page)
        case .makeCards(let blocks):
            PageToCardsSheet(page: page, cards: PageCardExtractor.cards(from: blocks)) { studySet in
                hapticTrigger.fire(.success)
                _ = studySet
            }
        case .reorder:
            BlockReorderSheet(controller: controller)
        }
    }
}

private enum PageEditorSheet: Identifiable {
    case linkStudySet
    case makeCards([PageBlock])
    case reorder

    var id: String {
        switch self {
        case .linkStudySet: "link"
        case .makeCards(let blocks): "cards-\(blocks.map(\.id.uuidString).joined())"
        case .reorder: "reorder"
        }
    }
}
