import SwiftData
import SwiftUI

/// Lets the user pick where a study set or folder should go.
struct MoveDestinationSheet: View {
    let itemName: String
    let currentFolder: StudyFolder?
    /// The folder being moved — hidden together with its subfolders.
    let movingFolder: StudyFolder?
    /// Off when moving several items from different places: every destination can be picked.
    var marksCurrentLocation = true
    let onSelect: (StudyFolder?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            List {
                Section {
                    destinationRow(title: String(localized: "Thư viện (ngoài cùng)", bundle: .appLanguage), systemImage: "tray.full", depth: 0, destination: nil)
                    ForEach(LibraryOrganizer.moveDestinations(excluding: movingFolder, context: modelContext), id: \.folder.persistentModelID) { entry in
                        destinationRow(title: entry.folder.name, systemImage: "folder.fill", depth: entry.depth, destination: entry.folder)
                    }
                } header: {
                    Text("Chuyển \"\(itemName)\" tới")
                }
            }
            .navigationTitle("Di chuyển")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 420)
    }

    private func destinationRow(title: String, systemImage: String, depth: Int, destination: StudyFolder?) -> some View {
        let isCurrentLocation = marksCurrentLocation && destination === currentFolder
        return Button {
            onSelect(destination)
            dismiss()
        } label: {
            HStack(spacing: Spacing.small) {
                Image(systemName: systemImage)
                    .foregroundStyle(.tint)
                    .frame(width: 24)
                Text(title)
                    .foregroundStyle(.primary)
                Spacer(minLength: Spacing.xSmall)
                if isCurrentLocation {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .accessibilityLabel("Vị trí hiện tại")
                }
            }
            .padding(.leading, CGFloat(depth) * Spacing.large)
            .frame(minHeight: HitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isCurrentLocation)
    }
}
