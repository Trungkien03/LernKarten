import SwiftUI
#if os(iOS)
import UIKit
typealias PlatformFont = UIFont
typealias PlatformColor = UIColor
#else
import AppKit
typealias PlatformFont = NSFont
typealias PlatformColor = NSColor
#endif

/// Inline styles the editor can toggle on a selection.
enum InlineStyle: CaseIterable {
    case bold, italic, underline, strikethrough, code

    /// Our own attribute: the source of truth for the style. Fonts and colours are derived from it.
    var key: NSAttributedString.Key {
        switch self {
        case .bold: NSAttributedString.Key("lk.bold")
        case .italic: NSAttributedString.Key("lk.italic")
        case .underline: NSAttributedString.Key("lk.underline")
        case .strikethrough: NSAttributedString.Key("lk.strike")
        case .code: NSAttributedString.Key("lk.code")
        }
    }

    static let linkKey = NSAttributedString.Key("lk.link")

    var title: String {
        switch self {
        case .bold: String(localized: "textStyle.bold", bundle: .appLanguage)
        case .italic: String(localized: "textStyle.italic", bundle: .appLanguage)
        case .underline: String(localized: "textStyle.underline", bundle: .appLanguage)
        case .strikethrough: String(localized: "textStyle.strikethrough", bundle: .appLanguage)
        case .code: String(localized: "block.kind.code", bundle: .appLanguage)
        }
    }

    var systemImage: String {
        switch self {
        case .bold: "bold"
        case .italic: "italic"
        case .underline: "underline"
        case .strikethrough: "strikethrough"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }
}

/// How the text of one block looks: size, weight, font, and whether it is dimmed (checked to-do).
struct BlockTextStyle: Equatable {
    enum Size: Equatable { case body, title1, title2, title3, code }

    var size: Size = .body
    var isBold = false
    var isItalic = false
    var isMonospaced = false
    var isDimmed = false
    var isStruckThrough = false
    /// Plain text only (code blocks).
    var allowsInlineStyles = true

    init(block: PageBlock) {
        switch block.kind {
        case .heading1: size = .title1; isBold = true
        case .heading2: size = .title2; isBold = true
        case .heading3: size = .title3; isBold = true
        case .code: size = .code; isMonospaced = true; allowsInlineStyles = false
        case .todo: isDimmed = block.isChecked; isStruckThrough = block.isChecked
        default: break
        }
    }

    var pointSize: CGFloat {
        #if os(iOS)
        let style: UIFont.TextStyle = switch size {
        case .body: .body
        case .title1: .title1
        case .title2: .title2
        case .title3: .title3
        case .code: .callout
        }
        return UIFont.preferredFont(forTextStyle: style).pointSize
        #else
        switch size {
        case .body: return 14
        case .title1: return 26
        case .title2: return 21
        case .title3: return 17
        case .code: return 13
        }
        #endif
    }

    func font(bold: Bool = false, italic: Bool = false, code: Bool = false) -> PlatformFont {
        let size = pointSize
        let isBold = self.isBold || bold
        let isItalic = self.isItalic || italic
        var font: PlatformFont = (isMonospaced || code)
            ? .monospacedSystemFont(ofSize: code && !isMonospaced ? size * 0.92 : size, weight: isBold ? .bold : .regular)
            : .systemFont(ofSize: size, weight: isBold ? .bold : .regular)
        if isItalic {
            #if os(iOS)
            if let descriptor = font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(.traitItalic)) {
                font = UIFont(descriptor: descriptor, size: font.pointSize)
            }
            #else
            let descriptor = font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(.italic))
            font = NSFont(descriptor: descriptor, size: font.pointSize) ?? font
            #endif
        }
        return font
    }

    var lineHeight: CGFloat {
        #if os(iOS)
        font().lineHeight
        #else
        let font = font()
        return ceil(font.ascender - font.descender + font.leading)
        #endif
    }

    var textColor: PlatformColor {
        #if os(iOS)
        isDimmed ? .secondaryLabel : .label
        #else
        isDimmed ? .secondaryLabelColor : .labelColor
        #endif
    }

    /// Attributes for newly typed text without inline styles.
    var typingAttributes: [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [.font: font(), .foregroundColor: textColor]
        if isStruckThrough { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        return attributes
    }
}

extension RichText {
    /// The text with our style keys plus the matching fonts and colours.
    func attributedString(style: BlockTextStyle) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for run in runs {
            var attributes: [NSAttributedString.Key: Any] = [:]
            if style.allowsInlineStyles {
                if run.isBold { attributes[InlineStyle.bold.key] = true }
                if run.isItalic { attributes[InlineStyle.italic.key] = true }
                if run.isUnderlined { attributes[InlineStyle.underline.key] = true }
                if run.isStrikethrough { attributes[InlineStyle.strikethrough.key] = true }
                if run.isCode { attributes[InlineStyle.code.key] = true }
                if let link = run.link { attributes[InlineStyle.linkKey] = link }
            }
            result.append(NSAttributedString(string: run.text, attributes: attributes))
        }
        Self.applyVisualAttributes(to: result, style: style)
        return result
    }

    /// Reads our style keys back; fonts and colours (and anything pasted from elsewhere) are ignored.
    init(attributedString: NSAttributedString) {
        var runs: [TextRun] = []
        let fullRange = NSRange(location: 0, length: attributedString.length)
        attributedString.enumerateAttributes(in: fullRange) { attributes, range, _ in
            let text = (attributedString.string as NSString).substring(with: range)
            runs.append(TextRun(
                text,
                isBold: attributes[InlineStyle.bold.key] != nil,
                isItalic: attributes[InlineStyle.italic.key] != nil,
                isUnderlined: attributes[InlineStyle.underline.key] != nil,
                isStrikethrough: attributes[InlineStyle.strikethrough.key] != nil,
                isCode: attributes[InlineStyle.code.key] != nil,
                link: attributes[InlineStyle.linkKey] as? String
            ))
        }
        self.init(runs: runs)
    }

    /// Sets fonts, colours and decorations from our style keys, over the whole text.
    static func applyVisualAttributes(to text: NSMutableAttributedString, style: BlockTextStyle) {
        let fullRange = NSRange(location: 0, length: text.length)
        guard fullRange.length > 0 else { return }
        text.enumerateAttributes(in: fullRange) { attributes, range, _ in
            let isCode = attributes[InlineStyle.code.key] != nil
            var visual: [NSAttributedString.Key: Any] = [
                .font: style.font(bold: attributes[InlineStyle.bold.key] != nil, italic: attributes[InlineStyle.italic.key] != nil, code: isCode),
                .foregroundColor: attributes[InlineStyle.linkKey] != nil ? PlatformColor.systemBlue : style.textColor,
            ]
            if attributes[InlineStyle.underline.key] != nil || attributes[InlineStyle.linkKey] != nil {
                visual[.underlineStyle] = NSUnderlineStyle.single.rawValue
            }
            if attributes[InlineStyle.strikethrough.key] != nil || style.isStruckThrough {
                visual[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }
            if isCode {
                visual[.backgroundColor] = PlatformColor.systemGray.withAlphaComponent(0.18)
                visual[.foregroundColor] = PlatformColor.systemPink
            }
            for key in [NSAttributedString.Key.underlineStyle, .strikethroughStyle, .backgroundColor, .link, .paragraphStyle, .shadow, .kern, .baselineOffset] {
                text.removeAttribute(key, range: range)
            }
            text.addAttributes(visual, range: range)
        }
    }
}
