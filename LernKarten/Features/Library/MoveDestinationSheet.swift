import SwiftData
import SwiftUI

/// Lets the user pick where a study set, page or folder should go.
/// Flashcard items can go into flashcard folders; pages into page folders or under another page.
struct MoveDestinationSheet: View {
    let itemName: String
    var kind: FolderContentKind = .studySets
    let currentLocation: LibraryDestination
    /// The folder being moved — hidden together with its subfolders.
    let movingFolder: StudyFolder?
    /// Pages being moved — hidden together with their sub-pages.
    var movingPages: [NotePage] = []
    /// Offers other pages as destinations (only when moving pages).
    var allowsPages = false
    /// Off when moving several items from different places: every destination can be picked.
    var marksCurrentLocation = true
    let onSelectDestination: (LibraryDestination) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    /// Folder-only destinations (study sets and folders).
    init(
        itemName: String,
        currentFolder: StudyFolder?,
        movingFolder: StudyFolder?,
        kind: FolderContentKind = .studySets,
        marksCurrentLocation: Bool = true,
        onSelect: @escaping (StudyFolder?) -> Void
    ) {
        self.itemName = itemName
        self.kind = kind
        self.currentLocation = LibraryDestination(currentFolder)
        self.movingFolder = movingFolder
        self.marksCurrentLocation = marksCurrentLocation
        self.onSelectDestination = { onSelect($0.folder) }
    }

    /// Page destinations: the top level, page folders and other pages.
    init(
        itemName: String,
        currentLocation: LibraryDestination,
        movingPages: [NotePage],
        marksCurrentLocation: Bool = true,
        onSelect: @escaping (LibraryDestination) -> Void
    ) {
        self.itemName = itemName
        self.kind = .pages
        self.currentLocation = currentLocation
        self.movingFolder = nil
        self.movingPages = movingPages
        self.allowsPages = true
        self.marksCurrentLocation = marksCurrentLocation
        self.onSelectDestination = onSelect
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    destinationRow(title: String(localized: "move.libraryRoot", bundle: .appLanguage), systemImage: "tray.full", depth: 0, destination: .top)
                    ForEach(LibraryOrganizer.moveDestinations(excluding: movingFolder, kind: kind, context: modelContext), id: \.folder.persistentModelID) { entry in
                        destinationRow(title: entry.folder.name, systemImage: "folder.fill", depth: entry.depth, destination: .folder(entry.folder))
                    }
                } header: {
                    Text("move.title \(itemName)")
                }
                if allowsPages {
                    let pageDestinations = LibraryOrganizer.pageDestinations(excluding: movingPages, context: modelContext)
                    if !pageDestinations.isEmpty {
                        Section("move.section.pages") {
                            ForEach(pageDestinations, id: \.page.persistentModelID) { entry in
                                destinationRow(
                                    title: entry.page.displayTitle,
                                    icon: entry.page.icon,
                                    systemImage: NotePage.defaultSystemImage,
                                    depth: entry.depth,
                                    destination: .page(entry.page)
                                )
                            }
                        }
                    }
                }
            }
            .navigationTitle("common.move")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 420)
    }

    private func destinationRow(title: String, icon: String = "", systemImage: String, depth: Int, destination: LibraryDestination) -> some View {
        let isCurrentLocation = marksCurrentLocation && destination.isSame(as: currentLocation)
        return Button {
            onSelectDestination(destination)
            dismiss()
        } label: {
            HStack(spacing: Spacing.small) {
                Group {
                    if icon.isEmpty {
                        Image(systemName: systemImage).foregroundStyle(.tint)
                    } else {
                        Text(icon)
                    }
                }
                .frame(width: 24)
                Text(title)
                    .foregroundStyle(.primary)
                Spacer(minLength: Spacing.xSmall)
                if isCurrentLocation {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .accessibilityLabel("move.currentLocation")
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
