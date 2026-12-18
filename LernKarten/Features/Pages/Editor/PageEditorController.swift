import Foundation
import Observation
import SwiftData

/// What a block's text view reports to the editor.
@MainActor
protocol BlockTextViewDelegate: AnyObject {
    /// Returns the block when the editor changed it further (e.g. a Markdown shortcut),
    /// so the text view can show that right away, before the next key press.
    func blockTextDidChange(_ id: UUID, text: RichText, isComposing: Bool) -> PageBlock?
    /// Returns false when the text view should insert a line break itself (inside a code block).
    func blockShouldHandleReturn(_ id: UUID, atUTF16Offset offset: Int) -> Bool
    func blockDidPressBackspaceAtStart(_ id: UUID)
    func blockDidPressTab(_ id: UUID, isShifted: Bool)
    func blockWantsFocusMove(from id: UUID, up: Bool) -> Bool
    func blockDidBeginEditing(_ id: UUID, textView: InlineStyleApplying)
    func blockDidEndEditing(_ id: UUID)
    /// Returns true when the paste was handled (several lines became blocks).
    func blockShouldPaste(_ id: UUID, string: String, atUTF16Offset offset: Int) -> Bool
    func blockWantsMove(_ id: UUID, up: Bool)
    /// Typing that reaches a block while the cursor is moving to another one (e.g. just after Return)
    /// goes to that other block. Returns true when the text was taken.
    func blockShouldRedirectTyping(from id: UUID, text: String) -> Bool
}

/// A text view that can toggle inline styles on its selection.
@MainActor
protocol InlineStyleApplying: AnyObject {
    func toggle(_ style: InlineStyle)
    func dismissKeyboard()
}

/// Owns the blocks of the page being edited, applies editing operations and saves them (debounced)
/// into the `NotePage`. Created once when the editor appears — never in a view's `init`.
@MainActor
@Observable
final class PageEditorController {
    private(set) var document: PageDocument
    /// Where the cursor should go next; the matching text view picks it up and clears it.
    var focusRequest: BlockFocus? {
        didSet { focusRequestDate = .now }
    }
    @ObservationIgnored private var focusRequestDate = Date.distantPast
    private(set) var focusedBlockID: UUID?

    @ObservationIgnored private let page: NotePage
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private weak var activeTextView: InlineStyleApplying?
    @ObservationIgnored private(set) var hasUnsavedChanges = false
    #if os(iOS)
    @ObservationIgnored lazy var keyboardAccessoryView = BlockKeyboardAccessory.makeView(controller: self)
    #endif

    init(page: NotePage) {
        self.page = page
        self.document = PageDocument(content: page.content)
    }

    // MARK: - Changing the document

    /// Every change goes through here, so it is saved and the cursor moves where the operation says.
    func perform(_ change: (inout PageDocument) -> BlockFocus?) {
        var document = self.document
        let focus = change(&document)
        guard document != self.document else {
            if let focus { focusRequest = focus }
            return
        }
        self.document = document
        if let focus { focusRequest = focus }
        scheduleSave()
    }

    func focus(_ id: UUID, offset: Int = .max) {
        focusRequest = BlockFocus(blockID: id, offset: offset)
    }

    func clearFocusRequest(for id: UUID) {
        if focusRequest?.blockID == id { focusRequest = nil }
    }

    func addBlock(_ kind: PageBlock.Kind, after id: UUID?) {
        perform { document -> BlockFocus? in
            let newID = document.insertBlock(kind, after: id)
            if kind == .divider {
                return BlockFocus(blockID: document.insertBlock(.text, after: newID), offset: 0)
            }
            return kind.hasText ? BlockFocus(blockID: newID, offset: 0) : nil
        }
    }

    /// Tapping below the last block: reuse an empty last text block or add one.
    func focusEndOfPage() {
        if let last = document.blocks.last, last.kind == .text, last.text.isEmpty {
            focus(last.id, offset: 0)
        } else {
            addBlock(.text, after: nil)
        }
    }

    func convert(_ id: UUID, to kind: PageBlock.Kind) {
        perform { document in
            // Typed "/…" to pick the kind: the command text goes away.
            if let block = document.block(withID: id), block.text.plainText.hasPrefix("/") {
                document.setText(RichText(), of: id)
            }
            return document.convert(id, to: kind)
        }
    }

    func toggle(_ style: InlineStyle) {
        activeTextView?.toggle(style)
    }

    func dismissKeyboard() {
        activeTextView?.dismissKeyboard()
    }

    // MARK: - Slash command

    /// Kinds matching the "/…" typed in the focused block, or nil when no command is being typed.
    func slashCommandMatches(for block: PageBlock) -> [PageBlock.Kind]? {
        let text = block.text.plainText
        guard block.kind == .text, text.hasPrefix("/"), !text.contains("\n"), text.count <= 20 else { return nil }
        let query = text.dropFirst().trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return PageBlock.Kind.allCases }
        return PageBlock.Kind.allCases.filter {
            $0.title.localizedStandardContains(query) || $0.rawValue.localizedStandardContains(query)
        }
    }

    // MARK: - Saving

    private func scheduleSave() {
        hasUnsavedChanges = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    /// Writes the blocks into the page right away (when leaving the page or the app).
    func save() {
        saveTask?.cancel()
        guard hasUnsavedChanges, page.modelContext != nil, !page.isDeleted else { return }
        page.content = document.content
        page.markAsUpdated()
        hasUnsavedChanges = false
    }

    /// The title changed: refresh the search text with it.
    func titleDidChange() {
        scheduleSave()
    }
}

// MARK: - Text view events

extension PageEditorController: BlockTextViewDelegate {
    func blockTextDidChange(_ id: UUID, text: RichText, isComposing: Bool) -> PageBlock? {
        var didConvert = false
        perform { document -> BlockFocus? in
            document.setText(text, of: id)
            // Don't convert while an input method (Telex, kana …) is still composing.
            guard !isComposing, let focus = document.applyMarkdownShortcut(to: id) else { return nil }
            didConvert = true
            // The view updates itself for a conversion in place; only a new block needs a focus request.
            return focus.blockID == id ? nil : focus
        }
        guard didConvert, let block = document.block(withID: id) else { return nil }
        return block
    }

    func blockShouldHandleReturn(_ id: UUID, atUTF16Offset offset: Int) -> Bool {
        guard let block = document.block(withID: id) else { return true }
        if block.kind == .code {
            // Return on an empty last line leaves the code block.
            let plain = block.text.plainText
            guard plain.hasSuffix("\n"), offset >= plain.utf16.count else { return false }
            perform { document -> BlockFocus? in
                document.setText(RichText(String(plain.dropLast())), of: id)
                return BlockFocus(blockID: document.insertBlock(.text, after: id), offset: 0)
            }
            return true
        }
        if let matches = slashCommandMatches(for: block), let first = matches.first {
            convert(id, to: first)
            return true
        }
        perform { $0.splitBlock(id, atUTF16Offset: offset) }
        return true
    }

    func blockDidPressBackspaceAtStart(_ id: UUID) {
        perform { $0.backspaceAtStart(of: id) }
    }

    func blockDidPressTab(_ id: UUID, isShifted: Bool) {
        perform { document -> BlockFocus? in
            if isShifted { document.outdent(id) } else { document.indent(id) }
            return nil
        }
    }

    func blockWantsFocusMove(from id: UUID, up: Bool) -> Bool {
        let editable = document.visibleBlocks.filter { $0.kind.hasText }
        guard let index = editable.firstIndex(where: { $0.id == id }) else { return false }
        let target = up ? index - 1 : index + 1
        guard editable.indices.contains(target) else { return false }
        focus(editable[target].id, offset: up ? .max : 0)
        return true
    }

    func blockDidBeginEditing(_ id: UUID, textView: InlineStyleApplying) {
        activeTextView = textView
        if focusedBlockID != id { focusedBlockID = id }
    }

    func blockDidEndEditing(_ id: UUID) {
        if focusedBlockID == id { focusedBlockID = nil }
        save()
    }

    func blockShouldPaste(_ id: UUID, string: String, atUTF16Offset offset: Int) -> Bool {
        guard string.contains(where: \.isNewline), document.block(withID: id)?.kind != .code else { return false }
        perform { $0.paste(string, into: id, atUTF16Offset: offset) }
        return true
    }

    func blockShouldRedirectTyping(from id: UUID, text: String) -> Bool {
        // Only right after the request: a request that was never picked up must not swallow typing.
        guard let request = focusRequest, request.blockID != id, Date.now.timeIntervalSince(focusRequestDate) < 0.5,
              let target = document.block(withID: request.blockID), target.kind.hasText else { return false }
        if text == "\n" {
            // Return again before the cursor arrived: act on the block it is going to.
            _ = blockShouldHandleReturn(request.blockID, atUTF16Offset: min(request.offset, target.text.utf16Count))
            return true
        }
        let offset = min(request.offset, target.text.utf16Count)
        perform { document -> BlockFocus? in
            let (before, after) = target.text.split(atUTF16Offset: offset)
            document.setText(before + RichText(text) + after, of: request.blockID)
            if let focus = document.applyMarkdownShortcut(to: request.blockID) { return focus }
            return BlockFocus(blockID: request.blockID, offset: offset + text.utf16.count)
        }
        return true
    }

    func blockWantsMove(_ id: UUID, up: Bool) {
        perform { document -> BlockFocus? in
            document.moveBlock(id, up: up)
            return nil
        }
        focus(id)
    }
}
