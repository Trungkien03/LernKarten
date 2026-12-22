import SwiftUI

/// A page in the page library: opens on tap, shows its sub-pages when expanded,
/// can be dragged into folders or onto another page.
struct PageTreeRow: View {
    let page: NotePage
    let actions: LibraryActions

    @State private var isExpanded = false
    @State private var isDropTargeted = false

    var body: some View {
        if page.childPageList.isEmpty {
            pageLink
        } else {
            DisclosureGroup(isExpanded: $isExpanded) {
                ForEach(page.sortedChildPages) { childPage in
                    PageTreeRow(page: childPage, actions: actions)
                }
            } label: {
                pageLink
            }
        }
    }

    private var pageLink: some View {
        NavigationLink(value: SidebarItem.page(page)) {
            PageRowLabel(page: page)
                .background(
                    RoundedRectangle(cornerRadius: CornerRadius.small)
                        .fill(Color.accentColor.opacity(isDropTargeted ? 0.15 : 0))
                        .padding(-Spacing.xxSmall)
                )
        }
        .draggable(LibraryItemTransfer(page)) {
            Label(page.displayTitle, systemImage: NotePage.defaultSystemImage)
                .padding(Spacing.xSmall)
        }
        .dropDestination(for: LibraryItemTransfer.self) { droppedItems, _ in
            let didMove = actions.dropItems(droppedItems, .page(page))
            if didMove { withMotionAwareAnimation { isExpanded = true } }
            return didMove
        } isTargeted: { isTargeted in
            isDropTargeted = isTargeted
        }
        // Swipe left: delete / move. Swipe right: new sub-page.
        .swipeActions(edge: .trailing) {
            Button("common.delete", systemImage: "trash", role: .destructive) { actions.deletePage(page) }
            Button("common.move", systemImage: "folder") { actions.movePage(page) }
                .tint(.indigo)
        }
        .swipeActions(edge: .leading) {
            Button("page.action.newSubpage", systemImage: "doc.badge.plus") {
                actions.createPage(.page(page))
                isExpanded = true
            }
            .tint(.teal)
        }
        .contextMenu {
            Button("page.action.newSubpage", systemImage: "doc.badge.plus") {
                actions.createPage(.page(page))
                isExpanded = true
            }
            Button("common.moveTo", systemImage: "folder") { actions.movePage(page) }
            Button("page.action.duplicate", systemImage: "plus.square.on.square") { actions.duplicatePage(page) }
            Divider()
            Button("page.action.delete", systemImage: "trash", role: .destructive) { actions.deletePage(page) }
        }
    }
}

/// Emoji (or the page symbol), title and the number of sub-pages.
struct PageRowLabel: View {
    let page: NotePage

    var body: some View {
        HStack(spacing: Spacing.small) {
            PageIconView(icon: page.icon, size: 17)
                .frame(width: 24)
            Text(page.displayTitle)
                .lineLimit(1)
                .foregroundStyle(page.title.isEmpty ? .secondary : .primary)
            Spacer(minLength: Spacing.xSmall)
            if !page.childPageList.isEmpty {
                Text("\(page.childPageList.count)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(String(localized: "page.subpageCount \(page.childPageList.count)", bundle: .appLanguage))
            }
        }
        .padding(.vertical, Spacing.xxSmall)
    }
}

/// The page's emoji, or the default page symbol when it has none.
struct PageIconView: View {
    let icon: String
    var size: CGFloat = 17

    var body: some View {
        if icon.isEmpty {
            Image(systemName: NotePage.defaultSystemImage)
                .font(.system(size: size))
                .foregroundStyle(.tint)
        } else {
            Text(icon)
                .font(.system(size: size))
        }
    }
}
