import SwiftUI
import UniformTypeIdentifiers

/// Picks a block kind; converts the block.
struct BlockKindMenu<Label: View>: View {
    let controller: PageEditorController
    let blockID: UUID
    @ViewBuilder let label: () -> Label

    var body: some View {
        Menu {
            ForEach(PageBlock.Kind.allCases) { kind in
                Button(kind.title, systemImage: kind.systemImage) {
                    controller.convert(blockID, to: kind)
                }
            }
        } label: {
            label()
        }
    }
}

/// What a block row asks the page screen to do.
struct BlockRowActions {
    let makeCards: (UUID) -> Void
}

/// One block: its handle menu, indentation, marker (bullet, number, checkbox …) and content.
struct BlockRowView: View, Equatable {
    let block: PageBlock
    let listNumber: Int
    let isFocused: Bool
    let focusRequest: BlockFocus?
    let hasChildren: Bool
    let controller: PageEditorController
    let actions: BlockRowActions
    /// The page has nothing else: always show the hint, so it's clear where to type.
    var isOnlyBlock = false

    @State private var isHovering = false
    @State private var isDropTargeted = false

    private static let indentWidth: CGFloat = 24

    /// The actions closure is left out: it only opens a sheet and never changes what the row shows.
    nonisolated static func == (lhs: BlockRowView, rhs: BlockRowView) -> Bool {
        lhs.block == rhs.block && lhs.listNumber == rhs.listNumber && lhs.isFocused == rhs.isFocused
            && lhs.focusRequest == rhs.focusRequest && lhs.hasChildren == rhs.hasChildren
            && lhs.isOnlyBlock == rhs.isOnlyBlock && lhs.controller === rhs.controller
    }

    private var style: BlockTextStyle { BlockTextStyle(block: block) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
            HStack(alignment: .top, spacing: Spacing.xxSmall) {
                handle
                Color.clear.frame(width: CGFloat(block.indent) * Self.indentWidth, height: 1)
                content
            }
            if isFocused, let matches = controller.slashCommandMatches(for: block) {
                slashCommandPalette(matches)
                    .padding(.leading, 28 + CGFloat(block.indent) * Self.indentWidth)
            }
        }
        .padding(.vertical, verticalPadding)
        .overlay(alignment: .top) {
            if isDropTargeted {
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(height: 2)
                    .offset(y: -1)
            }
        }
        .onHover { isHovering = $0 }
        .dropDestination(for: String.self) { items, _ in
            guard let first = items.first, let id = UUID(uuidString: first), id != block.id else { return false }
            controller.perform { document -> BlockFocus? in
                document.moveBlock(id, before: block.id)
                return nil
            }
            return true
        } isTargeted: { isDropTargeted = $0 }
    }

    private var verticalPadding: CGFloat {
        switch block.kind {
        case .heading1: Spacing.small
        case .heading2, .heading3: Spacing.xSmall
        default: 2
        }
    }

    // MARK: - Handle

    private var handle: some View {
        Menu {
            BlockKindMenu(controller: controller, blockID: block.id) {
                Label("block.action.turnInto", systemImage: "arrow.triangle.2.circlepath")
            }
            Button("block.action.addBelow", systemImage: "plus") {
                controller.addBlock(.text, after: block.id)
            }
            Button("common.duplicate", systemImage: "plus.square.on.square") {
                controller.perform { document -> BlockFocus? in
                    document.duplicateBlock(block.id)
                    return nil
                }
            }
            Divider()
            Button("block.action.moveUp", systemImage: "arrow.up") { controller.blockWantsMove(block.id, up: true) }
            Button("block.action.moveDown", systemImage: "arrow.down") { controller.blockWantsMove(block.id, up: false) }
            Button("block.action.indent", systemImage: "increase.indent") { controller.blockDidPressTab(block.id, isShifted: false) }
            Button("block.action.outdent", systemImage: "decrease.indent") { controller.blockDidPressTab(block.id, isShifted: true) }
            if block.kind == .table || block.kind.isListItem || block.kind == .text {
                Divider()
                Button("block.action.makeCards", systemImage: "rectangle.stack.badge.plus") { actions.makeCards(block.id) }
            }
            Divider()
            Button("block.action.delete", systemImage: "trash", role: .destructive) {
                controller.perform { $0.deleteBlock(block.id) }
            }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
                .frame(width: 24, height: max(style.lineHeight, 24))
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .opacity(isFocused || isHovering ? 1 : 0.001)
        .draggable(block.id.uuidString) {
            Label(block.kind.title, systemImage: block.kind.systemImage)
                .padding(Spacing.xSmall)
        }
        .accessibilityLabel(Text("block.options"))
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch block.kind {
        case .divider:
            // In its own stack: directly inside the row's HStack a divider is drawn vertically.
            VStack(spacing: 0) { Divider() }
                .padding(.vertical, Spacing.small)
                .frame(maxWidth: .infinity)
        case .table:
            if let table = block.table {
                TableBlockView(blockID: block.id, table: table, controller: controller)
            }
        case .quote:
            HStack(alignment: .top, spacing: Spacing.small) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.primary.opacity(0.7))
                    .frame(width: 3)
                textEditor
            }
            .fixedSize(horizontal: false, vertical: true)
        case .callout:
            HStack(alignment: .top, spacing: Spacing.small) {
                Menu {
                    ForEach(PageIconPicker.calloutIcons, id: \.self) { icon in
                        Button(icon) {
                            controller.perform { document -> BlockFocus? in
                                document.setCalloutIcon(icon, of: block.id)
                                return nil
                            }
                        }
                    }
                } label: {
                    Text(block.calloutIcon ?? PageBlock.defaultCalloutIcon)
                        .frame(height: style.lineHeight)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                textEditor
            }
            .padding(Spacing.small)
            .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: CornerRadius.small))
        case .code:
            textEditor
                .padding(Spacing.small)
                .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: CornerRadius.small))
        default:
            HStack(alignment: .top, spacing: Spacing.xSmall) {
                marker
                textEditor
            }
        }
    }

    @ViewBuilder
    private var marker: some View {
        let height = style.lineHeight
        switch block.kind {
        case .bulletedList:
            Text(verbatim: ["•", "◦", "▪︎"][block.indent % 3])
                .font(.system(size: style.pointSize))
                .frame(width: 18, height: height)
        case .numberedList:
            Text(verbatim: "\(listNumber).")
                .font(.system(size: style.pointSize).monospacedDigit())
                .frame(minWidth: 18, alignment: .trailing)
                .frame(height: height)
        case .todo:
            Button {
                controller.perform { document -> BlockFocus? in
                    document.toggleChecked(block.id)
                    return nil
                }
            } label: {
                Image(systemName: block.isChecked ? "checkmark.square.fill" : "square")
                    .font(.system(size: style.pointSize + 2))
                    .foregroundStyle(block.isChecked ? Color.accentColor : Color.secondary)
                    .frame(width: 22, height: height)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(block.isChecked ? Text("block.todo.done") : Text("block.todo.notDone"))
        case .toggle:
            Button {
                withMotionAwareAnimation {
                    controller.perform { document -> BlockFocus? in
                        document.toggleCollapsed(block.id)
                        return nil
                    }
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: style.pointSize * 0.8, weight: .semibold))
                    .rotationEffect(.degrees(block.isCollapsed ? 0 : 90))
                    .foregroundStyle(hasChildren ? Color.primary : Color.secondary)
                    .frame(width: 20, height: height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(block.isCollapsed ? Text("block.toggle.expand") : Text("block.toggle.collapse"))
        default:
            EmptyView()
        }
    }

    private var textEditor: some View {
        BlockTextView(blockID: block.id, text: block.text, style: style, focusRequest: focusRequest, controller: controller)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) {
                if block.text.isEmpty, let placeholder {
                    Text(placeholder)
                        .font(.system(size: style.pointSize, weight: style.isBold ? .bold : .regular))
                        .foregroundStyle(.tertiary)
                        .allowsHitTesting(false)
                        .lineLimit(1)
                }
            }
    }

    private var placeholder: String? {
        switch block.kind {
        case .text: isFocused || isOnlyBlock ? String(localized: "block.placeholder.slashCommand", bundle: .appLanguage) : nil
        case .heading1, .heading2, .heading3: block.kind.title
        case .bulletedList, .numberedList, .todo: String(localized: "block.placeholder.list", bundle: .appLanguage)
        case .toggle: String(localized: "block.kind.toggle", bundle: .appLanguage)
        case .quote: String(localized: "block.kind.quote", bundle: .appLanguage)
        case .callout, .code: isFocused ? block.kind.title : nil
        case .divider, .table: nil
        }
    }

    // MARK: - Slash command

    private func slashCommandPalette(_ matches: [PageBlock.Kind]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xSmall) {
                if matches.isEmpty {
                    Text("block.slashCommand.noMatches")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(matches.enumerated()), id: \.element) { index, kind in
                    Button {
                        controller.convert(block.id, to: kind)
                    } label: {
                        Label(kind.title, systemImage: kind.systemImage)
                            .font(.callout)
                            .padding(.horizontal, Spacing.small)
                            .padding(.vertical, Spacing.xSmall)
                            .background(
                                (index == 0 ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
