import SwiftData
import SwiftUI

/// A row in the flat "select several items" list of a library (flashcards or pages).
struct LibrarySelectableRow: View {
    let id: PersistentIdentifier
    let title: String
    let subtitle: String?
    let systemImage: String
    /// An emoji shown instead of `systemImage` (pages).
    var icon = ""
    @Binding var selectedItemIDs: Set<PersistentIdentifier>
    let onToggle: () -> Void

    var body: some View {
        let isSelected = selectedItemIDs.contains(id)
        HStack(spacing: Spacing.small) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .symbolEffect(.bounce, value: isSelected)
            Group {
                if icon.isEmpty {
                    Image(systemName: systemImage).foregroundStyle(.tint)
                } else {
                    Text(icon)
                }
            }
            .frame(width: 24)
            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                Text(title)
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: HitTarget.minimum)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelected {
                selectedItemIDs.remove(id)
            } else {
                selectedItemIDs.insert(id)
            }
            onToggle()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.1) : nil)
    }
}

/// The floating Move / Delete bar shown while selecting several library items.
struct LibrarySelectionBar: View {
    let selectedCount: Int
    let hint: String
    let onMove: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let hasSelection = selectedCount > 0
        VStack(spacing: Spacing.xSmall) {
            Text(hasSelection ? String(localized: "library.selection.count \(selectedCount)", bundle: .appLanguage) : hint)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            HStack(spacing: Spacing.small) {
                SelectionActionButton("common.move", systemImage: "folder", action: onMove)
                SelectionActionButton("common.delete", systemImage: "trash", role: .destructive, action: onDelete)
            }
            .disabled(!hasSelection)
        }
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: CornerRadius.xLarge))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, Spacing.medium)
        .padding(.bottom, Spacing.xSmall)
    }
}
