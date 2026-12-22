import SwiftUI

/// Shared logic of the iOS and macOS block text views: syncing text, styles and inline formatting.
@MainActor
class BlockTextCoordinator: NSObject {
    var blockID: UUID
    weak var delegate: BlockTextViewDelegate?
    var lastText: RichText?
    var style: BlockTextStyle?

    init(blockID: UUID, delegate: BlockTextViewDelegate) {
        self.blockID = blockID
        self.delegate = delegate
    }

    /// Replaces the view's text when the document changed it (not when the change came from typing).
    func sync(text: RichText, style: BlockTextStyle, storage: NSTextStorage, isComposing: Bool, selectedRange: () -> NSRange, setSelectedRange: (NSRange) -> Void) -> Bool {
        guard !isComposing, text != lastText || style != self.style else { return false }
        let selection = selectedRange()
        storage.setAttributedString(text.attributedString(style: style))
        lastText = text
        self.style = style
        let length = storage.length
        let location = min(selection.location, length)
        setSelectedRange(NSRange(location: location, length: min(selection.length, length - location)))
        return true
    }

    /// Called after every edit: restyles the text and reports it. When the editor converts the block
    /// (a Markdown shortcut such as "# "), the new text and style are shown at once, so key presses
    /// that follow quickly don't land in stale text.
    func textDidChange(storage: NSTextStorage, isComposing: Bool, selectedRange: NSRange, setSelectedRange: (NSRange) -> Void) {
        if !isComposing, let style {
            storage.beginEditing()
            RichText.applyVisualAttributes(to: storage, style: style)
            storage.endEditing()
        }
        let text = RichText(attributedString: storage)
        lastText = text
        guard let converted = delegate?.blockTextDidChange(blockID, text: text, isComposing: isComposing) else { return }
        let oldLength = storage.length
        let newStyle = BlockTextStyle(block: converted)
        storage.setAttributedString(converted.text.attributedString(style: newStyle))
        lastText = converted.text
        style = newStyle
        let location = max(0, min(storage.length, storage.length - (oldLength - selectedRange.location)))
        setSelectedRange(NSRange(location: location, length: 0))
    }

    /// Turns an inline style on or off for the selection (or for the text typed next).
    func toggle(_ inlineStyle: InlineStyle, storage: NSTextStorage, selectedRange: NSRange, typingAttributes: inout [NSAttributedString.Key: Any]) -> Bool {
        guard let style, style.allowsInlineStyles else { return false }
        let key = inlineStyle.key
        guard selectedRange.length > 0 else {
            if typingAttributes[key] != nil {
                typingAttributes.removeValue(forKey: key)
            } else {
                typingAttributes[key] = true
            }
            let sample = NSMutableAttributedString(string: " ", attributes: typingAttributes)
            RichText.applyVisualAttributes(to: sample, style: style)
            typingAttributes = sample.attributes(at: 0, effectiveRange: nil)
            return false
        }
        var everythingHasStyle = true
        storage.enumerateAttribute(key, in: selectedRange) { value, _, stop in
            if value == nil {
                everythingHasStyle = false
                stop.pointee = true
            }
        }
        storage.beginEditing()
        if everythingHasStyle {
            storage.removeAttribute(key, range: selectedRange)
        } else {
            storage.addAttribute(key, value: true, range: selectedRange)
        }
        RichText.applyVisualAttributes(to: storage, style: style)
        storage.endEditing()
        return true
    }
}

#if os(iOS)
import UIKit

/// One block's editable text: a self-sizing `UITextView` with inline formatting.
struct BlockTextView: UIViewRepresentable {
    let blockID: UUID
    let text: RichText
    let style: BlockTextStyle
    let focusRequest: BlockFocus?
    let controller: PageEditorController

    func makeCoordinator() -> Coordinator {
        Coordinator(blockID: blockID, delegate: controller)
    }

    func makeUIView(context: Context) -> BlockUITextView {
        let textView = BlockUITextView(usingTextLayoutManager: false)
        textView.coordinator = context.coordinator
        context.coordinator.textView = textView
        textView.delegate = context.coordinator
        textView.isScrollEnabled = false
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.allowsEditingTextAttributes = true
        textView.smartDashesType = .no
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.setContentHuggingPriority(.defaultHigh, for: .vertical)
        textView.inputAccessoryView = controller.keyboardAccessoryView
        return textView
    }

    func updateUIView(_ textView: BlockUITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.blockID = blockID
        textView.smartQuotesType = style.isMonospaced ? .no : .default
        textView.autocorrectionType = style.isMonospaced ? .no : .default
        textView.autocapitalizationType = style.isMonospaced ? .none : .sentences
        if coordinator.sync(
            text: text,
            style: style,
            storage: textView.textStorage,
            isComposing: textView.markedTextRange != nil,
            selectedRange: { textView.selectedRange },
            setSelectedRange: { textView.selectedRange = $0 }
        ) {
            if text.isEmpty { textView.typingAttributes = style.typingAttributes }
            textView.invalidateIntrinsicContentSize()
        }
        if let focusRequest, focusRequest.blockID == blockID {
            let controller = controller
            DispatchQueue.main.async {
                guard controller.focusRequest == focusRequest else { return }
                controller.clearFocusRequest(for: focusRequest.blockID)
                if !textView.isFirstResponder { textView.becomeFirstResponder() }
                let location = min(focusRequest.offset, textView.textStorage.length)
                textView.selectedRange = NSRange(location: location, length: 0)
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: BlockUITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? (uiView.bounds.width > 0 ? uiView.bounds.width : 320)
        let fitting = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(ceil(fitting.height), ceil(style.lineHeight)))
    }

    final class Coordinator: BlockTextCoordinator, UITextViewDelegate, InlineStyleApplying {
        weak var textView: BlockUITextView?

        func textViewDidChange(_ textView: UITextView) {
            textDidChange(
                storage: textView.textStorage,
                isComposing: textView.markedTextRange != nil,
                selectedRange: textView.selectedRange,
                setSelectedRange: { textView.selectedRange = $0 }
            )
            if lastText?.isEmpty == true, let style { textView.typingAttributes = style.typingAttributes }
            textView.invalidateIntrinsicContentSize()
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard let delegate else { return true }
            if !text.isEmpty, textView.markedTextRange == nil, delegate.blockShouldRedirectTyping(from: blockID, text: text) {
                return false
            }
            guard text == "\n" else { return true }
            if style?.isMonospaced == true && range.length > 0 { return true }
            if range.length > 0 {
                // Replace the selection first, then split where it was.
                textView.textStorage.replaceCharacters(in: range, with: "")
                textView.selectedRange = NSRange(location: range.location, length: 0)
                textViewDidChange(textView)
            }
            if delegate.blockShouldHandleReturn(blockID, atUTF16Offset: range.location) { return false }
            // Code block: a normal line break.
            textView.textStorage.replaceCharacters(in: NSRange(location: range.location, length: 0), with: NSAttributedString(string: "\n", attributes: textView.typingAttributes))
            textView.selectedRange = NSRange(location: range.location + 1, length: 0)
            textViewDidChange(textView)
            return false
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            delegate?.blockDidBeginEditing(blockID, textView: self)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            delegate?.blockDidEndEditing(blockID)
        }

        func toggle(_ inlineStyle: InlineStyle) {
            guard let textView else { return }
            let selection = textView.selectedRange
            var typingAttributes = textView.typingAttributes
            if toggle(inlineStyle, storage: textView.textStorage, selectedRange: selection, typingAttributes: &typingAttributes) {
                textView.selectedRange = selection
                textViewDidChange(textView)
            } else {
                textView.typingAttributes = typingAttributes
            }
        }

        func dismissKeyboard() {
            textView?.resignFirstResponder()
        }
    }
}

/// Handles Backspace at the start, multi-line paste, Tab and the formatting shortcuts.
final class BlockUITextView: UITextView {
    weak var coordinator: BlockTextView.Coordinator?

    override func deleteBackward() {
        if selectedRange == NSRange(location: 0, length: 0), let coordinator {
            coordinator.delegate?.blockDidPressBackspaceAtStart(coordinator.blockID)
            return
        }
        super.deleteBackward()
    }

    override func paste(_ sender: Any?) {
        if let string = UIPasteboard.general.string, let coordinator, let delegate = coordinator.delegate {
            if selectedRange.length > 0 {
                textStorage.replaceCharacters(in: selectedRange, with: "")
                coordinator.textViewDidChange(self)
            }
            if delegate.blockShouldPaste(coordinator.blockID, string: string, atUTF16Offset: selectedRange.location) { return }
        }
        super.paste(sender)
    }

    override func toggleBoldface(_ sender: Any?) { coordinator?.toggle(.bold) }
    override func toggleItalics(_ sender: Any?) { coordinator?.toggle(.italic) }
    override func toggleUnderline(_ sender: Any?) { coordinator?.toggle(.underline) }

    override var keyCommands: [UIKeyCommand]? {
        let commands = [
            UIKeyCommand(input: "\t", modifierFlags: [], action: #selector(indentBlock)),
            UIKeyCommand(input: "\t", modifierFlags: .shift, action: #selector(outdentBlock)),
            UIKeyCommand(title: String(localized: "textStyle.strikethrough", bundle: .appLanguage), action: #selector(toggleStrikethrough), input: "x", modifierFlags: [.command, .shift]),
            UIKeyCommand(title: String(localized: "block.kind.code", bundle: .appLanguage), action: #selector(toggleCode), input: "e", modifierFlags: .command),
            UIKeyCommand(title: String(localized: "block.action.moveUp", bundle: .appLanguage), action: #selector(moveBlockUp), input: UIKeyCommand.inputUpArrow, modifierFlags: [.command, .alternate]),
            UIKeyCommand(title: String(localized: "block.action.moveDown", bundle: .appLanguage), action: #selector(moveBlockDown), input: UIKeyCommand.inputDownArrow, modifierFlags: [.command, .alternate]),
        ]
        commands.forEach { $0.wantsPriorityOverSystemBehavior = true }
        return commands
    }

    @objc private func indentBlock() { sendTab(isShifted: false) }
    @objc private func outdentBlock() { sendTab(isShifted: true) }
    @objc private func toggleStrikethrough() { coordinator?.toggle(.strikethrough) }
    @objc private func toggleCode() { coordinator?.toggle(.code) }
    @objc private func moveBlockUp() { sendMove(up: true) }
    @objc private func moveBlockDown() { sendMove(up: false) }

    private func sendTab(isShifted: Bool) {
        guard let coordinator else { return }
        coordinator.delegate?.blockDidPressTab(coordinator.blockID, isShifted: isShifted)
    }

    private func sendMove(up: Bool) {
        guard let coordinator else { return }
        coordinator.delegate?.blockWantsMove(coordinator.blockID, up: up)
    }
}

#else
import AppKit

/// One block's editable text: a self-sizing `NSTextView` with inline formatting.
struct BlockTextView: NSViewRepresentable {
    let blockID: UUID
    let text: RichText
    let style: BlockTextStyle
    let focusRequest: BlockFocus?
    let controller: PageEditorController

    func makeCoordinator() -> Coordinator {
        Coordinator(blockID: blockID, delegate: controller)
    }

    func makeNSView(context: Context) -> BlockNSTextView {
        let textView = BlockNSTextView(usingTextLayoutManager: false)
        textView.coordinator = context.coordinator
        context.coordinator.textView = textView
        textView.delegate = context.coordinator
        textView.textStorage?.delegate = context.coordinator
        textView.isRichText = true
        textView.drawsBackground = false
        textView.allowsUndo = true
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = false
        textView.isVerticallyResizable = false
        textView.isHorizontallyResizable = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.importsGraphics = false
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return textView
    }

    func updateNSView(_ textView: BlockNSTextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.blockID = blockID
        textView.isAutomaticQuoteSubstitutionEnabled = !style.isMonospaced
        textView.isAutomaticSpellingCorrectionEnabled = false
        guard let storage = textView.textStorage else { return }
        if coordinator.sync(
            text: text,
            style: style,
            storage: storage,
            isComposing: textView.hasMarkedText(),
            selectedRange: { textView.selectedRange() },
            setSelectedRange: { textView.setSelectedRange($0) }
        ) {
            if text.isEmpty { textView.typingAttributes = style.typingAttributes }
            textView.invalidateIntrinsicContentSize()
        }
        if let focusRequest, focusRequest.blockID == blockID {
            Self.applyFocus(focusRequest, to: textView, controller: controller, attempts: 4)
        }
    }

    /// A new block's view may not be in a window yet: try again on the next run loop turns.
    private static func applyFocus(_ focusRequest: BlockFocus, to textView: BlockNSTextView, controller: PageEditorController, attempts: Int) {
        DispatchQueue.main.async {
            guard controller.focusRequest == focusRequest else { return }
            guard let window = textView.window else {
                if attempts > 0 { applyFocus(focusRequest, to: textView, controller: controller, attempts: attempts - 1) }
                return
            }
            controller.clearFocusRequest(for: focusRequest.blockID)
            if window.firstResponder !== textView { window.makeFirstResponder(textView) }
            let location = min(focusRequest.offset, textView.textStorage?.length ?? 0)
            textView.setSelectedRange(NSRange(location: location, length: 0))
        }
    }

    /// Measures in a separate layout (cached per width) and never touches the view's own text container:
    /// SwiftUI also proposes widths such as 0 while it settles a split view, and writing those into the
    /// container left the text laid out 0 points wide, so nothing was drawn.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: BlockNSTextView, context: Context) -> CGSize? {
        guard let storage = nsView.textStorage else { return nil }
        let proposed = proposal.width.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let width = proposed ?? (nsView.bounds.width > 0 ? nsView.bounds.width : 400)
        let height = context.coordinator.height(of: storage, width: width)
        return CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? width, height: max(ceil(height), ceil(style.lineHeight)))
    }

    final class Coordinator: BlockTextCoordinator, NSTextViewDelegate, NSTextStorageDelegate, InlineStyleApplying {
        weak var textView: BlockNSTextView?
        /// Text heights by width, cleared whenever the text or its attributes change.
        private var heightCache: [CGFloat: CGFloat] = [:]

        func height(of storage: NSTextStorage, width: CGFloat) -> CGFloat {
            if let cached = heightCache[width] { return cached }
            let measuredStorage = NSTextStorage(attributedString: storage)
            let layoutManager = NSLayoutManager()
            let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
            container.lineFragmentPadding = 0
            layoutManager.addTextContainer(container)
            measuredStorage.addLayoutManager(layoutManager)
            layoutManager.ensureLayout(for: container)
            let height = layoutManager.usedRect(for: container).height
            if heightCache.count > 8 { heightCache.removeAll() }
            heightCache[width] = height
            return height
        }

        nonisolated func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions, range editedRange: NSRange, changeInLength delta: Int) {
            MainActor.assumeIsolated { heightCache.removeAll() }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView, let storage = textView.textStorage else { return }
            textDidChange(
                storage: storage,
                isComposing: textView.hasMarkedText(),
                selectedRange: textView.selectedRange(),
                setSelectedRange: { textView.setSelectedRange($0) }
            )
            if lastText?.isEmpty == true, let style { textView.typingAttributes = style.typingAttributes }
            textView.invalidateIntrinsicContentSize()
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            guard let delegate, let replacementString, !replacementString.isEmpty, !textView.hasMarkedText() else { return true }
            return !delegate.blockShouldRedirectTyping(from: blockID, text: replacementString)
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard let delegate else { return false }
            if commandSelector == #selector(NSResponder.insertNewline(_:)), delegate.blockShouldRedirectTyping(from: blockID, text: "\n") {
                return true
            }
            let selection = textView.selectedRange()
            switch commandSelector {
            case #selector(NSResponder.insertNewline(_:)):
                if selection.length > 0 {
                    textView.insertText("", replacementRange: selection)
                }
                return delegate.blockShouldHandleReturn(blockID, atUTF16Offset: textView.selectedRange().location)
            case #selector(NSResponder.insertTab(_:)):
                delegate.blockDidPressTab(blockID, isShifted: false)
                return true
            case #selector(NSResponder.insertBacktab(_:)):
                delegate.blockDidPressTab(blockID, isShifted: true)
                return true
            case #selector(NSResponder.deleteBackward(_:)):
                guard selection == NSRange(location: 0, length: 0) else { return false }
                delegate.blockDidPressBackspaceAtStart(blockID)
                return true
            case #selector(NSResponder.moveUp(_:)):
                return isCaretOnFirstLine(of: textView) && delegate.blockWantsFocusMove(from: blockID, up: true)
            case #selector(NSResponder.moveDown(_:)):
                return isCaretOnLastLine(of: textView) && delegate.blockWantsFocusMove(from: blockID, up: false)
            default:
                return false
            }
        }

        private func caretLineRect(of textView: NSTextView) -> (line: CGRect, used: CGRect)? {
            guard let layoutManager = textView.layoutManager, let container = textView.textContainer else { return nil }
            let used = layoutManager.usedRect(for: container)
            guard layoutManager.numberOfGlyphs > 0 else { return (used, used) }
            let characterIndex = min(textView.selectedRange().location, max((textView.string as NSString).length - 1, 0))
            let glyphIndex = layoutManager.glyphIndexForCharacter(at: characterIndex)
            var line = layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            if textView.selectedRange().location >= (textView.string as NSString).length, textView.string.hasSuffix("\n") {
                line = layoutManager.extraLineFragmentRect
            }
            return (line, used)
        }

        private func isCaretOnFirstLine(of textView: NSTextView) -> Bool {
            guard let rects = caretLineRect(of: textView) else { return true }
            return rects.line.minY <= rects.used.minY + 0.5
        }

        private func isCaretOnLastLine(of textView: NSTextView) -> Bool {
            guard let rects = caretLineRect(of: textView) else { return true }
            return rects.line.maxY >= rects.used.maxY - 0.5
        }

        func didBegin() {
            delegate?.blockDidBeginEditing(blockID, textView: self)
        }

        func didEnd() {
            delegate?.blockDidEndEditing(blockID)
        }

        func toggle(_ inlineStyle: InlineStyle) {
            guard let textView, let storage = textView.textStorage else { return }
            let selection = textView.selectedRange()
            var typingAttributes = textView.typingAttributes
            if toggle(inlineStyle, storage: storage, selectedRange: selection, typingAttributes: &typingAttributes) {
                textView.setSelectedRange(selection)
                textDidChange(Notification(name: NSText.didChangeNotification))
            } else {
                textView.typingAttributes = typingAttributes
            }
        }

        func dismissKeyboard() {
            textView?.window?.makeFirstResponder(nil)
        }

        func handlePaste(_ string: String, in textView: NSTextView) -> Bool {
            guard let delegate else { return false }
            let selection = textView.selectedRange()
            guard string.contains(where: \.isNewline) else { return false }
            if selection.length > 0 {
                textView.insertText("", replacementRange: selection)
            }
            return delegate.blockShouldPaste(blockID, string: string, atUTF16Offset: textView.selectedRange().location)
        }
    }
}

/// Reports focus changes and handles multi-line paste and the formatting shortcuts.
final class BlockNSTextView: NSTextView {
    weak var coordinator: BlockTextView.Coordinator?

    /// The text container follows the width SwiftUI gives the view, so the text wraps and draws in it.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        guard let container = textContainer, newSize.width > 0, abs(container.containerSize.width - newSize.width) > 0.5 else { return }
        container.containerSize = CGSize(width: newSize.width, height: .greatestFiniteMagnitude)
        needsDisplay = true
    }

    override func becomeFirstResponder() -> Bool {
        let didBecome = super.becomeFirstResponder()
        if didBecome { coordinator?.didBegin() }
        return didBecome
    }

    override func resignFirstResponder() -> Bool {
        let didResign = super.resignFirstResponder()
        if didResign { coordinator?.didEnd() }
        return didResign
    }

    override func paste(_ sender: Any?) {
        if let string = NSPasteboard.general.string(forType: .string), coordinator?.handlePaste(string, in: self) == true {
            return
        }
        super.paste(sender)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self, let coordinator else { return super.performKeyEquivalent(with: event) }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch (flags, key) {
        case ([.command], "b"): coordinator.toggle(.bold)
        case ([.command], "i"): coordinator.toggle(.italic)
        case ([.command], "u"): coordinator.toggle(.underline)
        case ([.command], "e"): coordinator.toggle(.code)
        case ([.command, .shift], "x"): coordinator.toggle(.strikethrough)
        default:
            if flags.contains([.command, .option]), event.keyCode == 126 || event.keyCode == 125 {
                coordinator.delegate?.blockWantsMove(coordinator.blockID, up: event.keyCode == 126)
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
        return true
    }
}
#endif
