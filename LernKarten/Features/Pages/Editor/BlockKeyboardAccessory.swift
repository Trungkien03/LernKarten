#if os(iOS)
import SwiftUI
import UIKit

/// The bar above the iPhone / iPad keyboard: block kind, inline styles, indent, move and hide keyboard.
enum BlockKeyboardAccessory {
    @MainActor
    static func makeView(controller: PageEditorController) -> UIView {
        let container = UIInputView(frame: CGRect(x: 0, y: 0, width: 320, height: 46), inputViewStyle: .keyboard)
        container.allowsSelfSizing = false
        let hosting = UIHostingController(rootView: BlockKeyboardBar(controller: controller))
        hosting.view.backgroundColor = .clear
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            hosting.view.topAnchor.constraint(equalTo: container.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        container.autoresizingMask = [.flexibleWidth]
        return container
    }
}

struct BlockKeyboardBar: View {
    let controller: PageEditorController

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xxSmall) {
                    if let id = controller.focusedBlockID {
                        BlockKindMenu(controller: controller, blockID: id) {
                            barIcon("plus.square.on.square")
                        }
                        .accessibilityLabel(Text("block.action.turnInto"))
                    }
                    ForEach(InlineStyle.allCases, id: \.self) { style in
                        barButton(style.title, systemImage: style.systemImage) { controller.toggle(style) }
                    }
                    Divider().frame(height: 22)
                    barButton(String(localized: "block.action.outdent", bundle: .appLanguage), systemImage: "decrease.indent") {
                        if let id = controller.focusedBlockID { controller.blockDidPressTab(id, isShifted: true) }
                    }
                    barButton(String(localized: "block.action.indent", bundle: .appLanguage), systemImage: "increase.indent") {
                        if let id = controller.focusedBlockID { controller.blockDidPressTab(id, isShifted: false) }
                    }
                    barButton(String(localized: "block.action.moveUp", bundle: .appLanguage), systemImage: "arrow.up") {
                        if let id = controller.focusedBlockID { controller.blockWantsMove(id, up: true) }
                    }
                    barButton(String(localized: "block.action.moveDown", bundle: .appLanguage), systemImage: "arrow.down") {
                        if let id = controller.focusedBlockID { controller.blockWantsMove(id, up: false) }
                    }
                }
                .padding(.horizontal, Spacing.xSmall)
            }
            Divider().frame(height: 22)
            barButton(String(localized: "editor.action.hideKeyboard", bundle: .appLanguage), systemImage: "keyboard.chevron.compact.down") {
                controller.dismissKeyboard()
            }
            .padding(.horizontal, Spacing.xxSmall)
        }
        .frame(height: 46)
        .tint(.primary)
    }

    private func barButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            barIcon(systemImage)
        }
        .accessibilityLabel(Text(title))
    }

    private func barIcon(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .medium))
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
    }
}
#endif
