import CoreGraphics

/// Spacing scale on the 4-pt / 8-pt grid recommended by the Human Interface Guidelines.
/// Use these tokens instead of literal numbers so every screen breathes the same way.
enum Spacing {
    /// 4 pt — between an icon and its label, or tightly related text lines.
    static let xxSmall: CGFloat = 4
    /// 8 pt — between items inside one group.
    static let xSmall: CGFloat = 8
    /// 12 pt — between rows of controls.
    static let small: CGFloat = 12
    /// 16 pt — standard content padding (matches system list / form margins).
    static let medium: CGFloat = 16
    /// 20 pt — padding inside cards and between cards.
    static let large: CGFloat = 20
    /// 24 pt — between major sections.
    static let xLarge: CGFloat = 24
    /// 32 pt — around hero / empty-state content.
    static let xxLarge: CGFloat = 32
}

enum CornerRadius {
    /// Small chips, highlights.
    static let small: CGFloat = 8
    /// Buttons, text fields, answer options.
    static let medium: CGFloat = 12
    /// Cards and panels.
    static let large: CGFloat = 16
    /// Hero flashcard.
    static let xLarge: CGFloat = 24
}

/// Readable content widths so lines never stretch across a full Mac or iPad screen.
enum ContentWidth {
    static let reading: CGFloat = 720
    static let flashcard: CGFloat = 720
    static let form: CGFloat = 640
    static let grid: CGFloat = 960
}

/// Minimum interactive size from the HIG (44 × 44 pt).
enum HitTarget {
    static let minimum: CGFloat = 44
}
