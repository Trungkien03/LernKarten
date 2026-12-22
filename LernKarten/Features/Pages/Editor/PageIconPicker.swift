import SwiftUI

/// Picks the page's emoji: common choices for German notes, any typed emoji, or none.
struct PageIconPicker: View {
    @Binding var icon: String
    @Environment(\.dismiss) private var dismiss
    @State private var customIcon = ""

    static let suggestions = [
        "📘", "📗", "📕", "📙", "📓", "📝", "✏️", "🗂️", "📌", "⭐️",
        "🇩🇪", "🇦🇹", "🇨🇭", "🇻🇳", "🗣️", "👂", "💬", "🔤", "🔠", "🧠",
        "⏰", "📅", "🏠", "🍽️", "🛒", "🚆", "✈️", "🏥", "💼", "🎓",
        "👨‍👩‍👧", "❤️", "🎵", "⚽️", "🌦️", "🔢", "💶", "✅", "❗️", "💡",
    ]

    static let calloutIcons = ["💡", "⚠️", "❗️", "📌", "✅", "ℹ️", "🇩🇪", "🧠", "📝", "⭐️"]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: Spacing.xxSmall), count: 8), spacing: Spacing.xxSmall) {
                ForEach(Self.suggestions, id: \.self) { emoji in
                    Button {
                        choose(emoji)
                    } label: {
                        Text(emoji)
                            .font(.title2)
                            .frame(width: 36, height: 36)
                            .background(emoji == icon ? Color.accentColor.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                TextField("page.icon.otherEmoji", text: $customIcon)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { if let first = customIcon.first { choose(String(first)) } }
                    .onChange(of: customIcon) { _, newValue in
                        if let first = newValue.first, first.unicodeScalars.first?.properties.isEmojiPresentation == true || first.unicodeScalars.count > 1 {
                            choose(String(first))
                        }
                    }
                if !icon.isEmpty {
                    Button("page.icon.remove", role: .destructive) { choose("") }
                }
            }
        }
        .padding()
        .frame(minWidth: 320)
        .presentationCompactAdaptation(.popover)
    }

    private func choose(_ emoji: String) {
        icon = emoji
        dismiss()
    }
}
