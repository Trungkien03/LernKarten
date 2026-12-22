import SwiftUI

/// Reorders blocks by dragging in a list — easier on a phone than dragging inside the editor.
struct BlockReorderSheet: View {
    let controller: PageEditorController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(controller.document.blocks) { block in
                    HStack(spacing: Spacing.small) {
                        Image(systemName: block.kind.systemImage)
                            .foregroundStyle(.secondary)
                            .frame(width: 24)
                        Text(summary(of: block))
                            .lineLimit(1)
                            .foregroundStyle(block.plainText.isEmpty ? .secondary : .primary)
                    }
                    .padding(.leading, CGFloat(block.indent) * Spacing.medium)
                }
                .onMove { source, destination in
                    controller.perform { document -> BlockFocus? in
                        document.move(fromOffsets: source, toOffset: destination)
                        return nil
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { controller.document.blocks[$0].id }
                    controller.perform { document -> BlockFocus? in
                        ids.forEach { document.deleteBlock($0) }
                        return nil
                    }
                }
            }
            #if os(iOS)
            .environment(\.editMode, .constant(.active))
            #endif
            .navigationTitle("editor.reorderBlocks")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 480)
    }

    private func summary(of block: PageBlock) -> String {
        let text = block.plainText.replacingOccurrences(of: "\n", with: " ")
        return text.isEmpty ? block.kind.title : text
    }
}
