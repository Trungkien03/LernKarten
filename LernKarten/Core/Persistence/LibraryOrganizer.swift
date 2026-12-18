import Foundation
import SwiftData

/// Where an item of the library can be moved: the top level, a folder, or (for pages) under another page.
enum LibraryDestination {
    case top
    case folder(StudyFolder)
    case page(NotePage)

    init(_ folder: StudyFolder?) {
        self = folder.map(LibraryDestination.folder) ?? .top
    }

    /// The folder, or `nil` for the top level and for pages.
    var folder: StudyFolder? {
        if case .folder(let folder) = self { return folder }
        return nil
    }

    func isSame(as other: LibraryDestination) -> Bool {
        switch (self, other) {
        case (.top, .top): true
        case (.folder(let lhs), .folder(let rhs)): lhs === rhs
        case (.page(let lhs), .page(let rhs)): lhs === rhs
        default: false
        }
    }
}

/// Creates, moves and deletes folders, and files study sets and pages into them.
/// Flashcard folders and page folders use the same rules.
enum LibraryOrganizer {
    enum MoveError: LocalizedError, Equatable {
        case folderIntoItself
        case pageIntoItself
        case folderIntoPage

        var errorDescription: String? {
            switch self {
            case .folderIntoItself: String(localized: "Không thể chuyển thư mục vào chính nó hoặc thư mục con của nó.", bundle: .appLanguage)
            case .pageIntoItself: String(localized: "Không thể chuyển trang vào chính nó hoặc trang con của nó.", bundle: .appLanguage)
            case .folderIntoPage: String(localized: "Không thể chuyển thư mục vào một trang.", bundle: .appLanguage)
            }
        }
    }

    /// The new folder gets the parent's kind; at the top level, `kind` decides.
    @MainActor
    @discardableResult
    static func createFolder(named name: String, in parentFolder: StudyFolder?, kind: FolderContentKind = .studySets, context: ModelContext) -> StudyFolder {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = StudyFolder(
            name: trimmedName.isEmpty ? String(localized: "Thư mục mới", bundle: .appLanguage) : trimmedName,
            contentKind: parentFolder?.contentKind ?? kind
        )
        context.insert(folder)
        folder.parent = parentFolder
        parentFolder?.markAsUpdated()
        return folder
    }

    /// `destination == nil` moves the set to the top of the library.
    static func move(_ studySet: StudySet, to destination: StudyFolder?) {
        guard studySet.folder !== destination else { return }
        studySet.folder?.markAsUpdated()
        studySet.folder = destination
        destination?.markAsUpdated()
    }

    /// `destination == nil` moves the folder to the top of the library.
    static func move(_ folder: StudyFolder, to destination: StudyFolder?) throws {
        if let destination, destination.isWithin(folder) {
            throw MoveError.folderIntoItself
        }
        guard folder.parent !== destination else { return }
        folder.parent?.markAsUpdated()
        folder.parent = destination
        destination?.markAsUpdated()
    }

    /// Deletes only the folder: its study sets and subfolders move up to the parent folder,
    /// so nothing the user created is lost.
    @MainActor
    static func deleteFolder(_ folder: StudyFolder, context: ModelContext) {
        let parentFolder = folder.parent
        for studySet in folder.studySetList where !studySet.isDeleted {
            studySet.folder = parentFolder
        }
        for subfolder in folder.subfolderList where !subfolder.isDeleted {
            subfolder.parent = parentFolder
        }
        for page in folder.pageList where !page.isDeleted {
            page.folder = parentFolder
        }
        parentFolder?.markAsUpdated()
        context.delete(folder)
    }

    /// Deletes the folder together with every subfolder and study set inside it.
    @MainActor
    static func deleteFolderAndContents(_ folder: StudyFolder, context: ModelContext) {
        folder.parent?.markAsUpdated()
        for subfolder in folder.subfolderList {
            deleteFolderAndContents(subfolder, context: context)
        }
        folder.studySetList.forEach(context.delete)
        folder.pageList.forEach { deletePage($0, context: context) }
        context.delete(folder)
    }

    // MARK: - Several items at once

    /// Moves several folders and study sets. Items inside another selected folder move along with it
    /// and are left where they are. Folders that cannot go into the destination (itself or a subfolder)
    /// are skipped and returned.
    @MainActor
    @discardableResult
    static func move(folders: [StudyFolder], studySets: [StudySet], to destination: StudyFolder?) -> (movedCount: Int, skippedFolders: [StudyFolder]) {
        let topFolders = folders.filter { folder in !folders.contains { $0 !== folder && folder.isWithin($0) } }
        let looseStudySets = studySets.filter { studySet in
            guard let folder = studySet.folder else { return true }
            return !topFolders.contains { folder.isWithin($0) }
        }
        var movedCount = 0
        var skippedFolders: [StudyFolder] = []
        for folder in topFolders {
            do {
                try move(folder, to: destination)
                movedCount += 1
            } catch {
                skippedFolders.append(folder)
            }
        }
        for studySet in looseStudySets {
            move(studySet, to: destination)
            movedCount += 1
        }
        return (movedCount, skippedFolders)
    }

    /// Deletes the selected study sets and pages, then the selected folders (deepest first).
    /// Like `deleteFolder`, a deleted folder's other contents move up to its parent.
    @MainActor
    static func delete(folders: [StudyFolder], studySets: [StudySet], pages: [NotePage] = [], context: ModelContext) {
        for studySet in studySets {
            studySet.folder?.markAsUpdated()
            context.delete(studySet)
        }
        // A page inside another selected page goes with it.
        let topPages = pages.filter { page in !pages.contains { $0 !== page && page.isWithin($0) } }
        for page in topPages where !page.isDeleted {
            deletePage(page, context: context)
        }
        let deepestFirst = folders.sorted { $0.ancestors.count > $1.ancestors.count }
        for folder in deepestFirst {
            deleteFolder(folder, context: context)
        }
    }

    // MARK: - Cards

    /// Moves cards to another study set, keeping their learning progress. Returns how many moved.
    @discardableResult
    static func move(_ cards: [Flashcard], to destination: StudySet) -> Int {
        var movedCount = 0
        for card in cards where card.studySet !== destination {
            card.studySet?.markAsUpdated()
            card.position = destination.nextCardPosition
            card.studySet = destination
            movedCount += 1
        }
        destination.markAsUpdated()
        return movedCount
    }

    /// Copies cards (term, definition, star) into another study set with fresh progress.
    @MainActor
    @discardableResult
    static func copy(_ cards: [Flashcard], to destination: StudySet, context: ModelContext) -> Int {
        var nextPosition = destination.nextCardPosition
        for card in cards {
            let copiedCard = Flashcard(term: card.term, definition: card.definition, position: nextPosition, isStarred: card.isStarred)
            context.insert(copiedCard)
            copiedCard.studySet = destination
            nextPosition += 1
        }
        destination.markAsUpdated()
        return cards.count
    }

    /// A new, empty study set in `folder`, e.g. to split cards out of a big set.
    @MainActor
    static func createStudySet(named title: String, in folder: StudyFolder?, context: ModelContext) -> StudySet {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let studySet = StudySet(title: trimmedTitle.isEmpty ? String(localized: "Học phần mới", bundle: .appLanguage) : trimmedTitle)
        context.insert(studySet)
        studySet.folder = folder
        return studySet
    }

    /// A copy of the set's cards in the same folder, with fresh progress.
    @MainActor
    @discardableResult
    static func duplicate(_ studySet: StudySet, context: ModelContext) -> StudySet {
        let copiedSet = StudySet(
            title: String(localized: "\(studySet.title) (bản sao)", bundle: .appLanguage),
            summary: studySet.summary
        )
        context.insert(copiedSet)
        copiedSet.folder = studySet.folder
        copy(studySet.orderedCards, to: copiedSet, context: context)
        return copiedSet
    }

    // MARK: - Destinations

    /// Folders a study set or folder can be moved into, depth-first with their nesting level.
    /// When moving a folder, that folder and everything inside it are left out.
    @MainActor
    static func moveDestinations(excluding movingFolder: StudyFolder?, kind: FolderContentKind = .studySets, context: ModelContext) -> [(folder: StudyFolder, depth: Int)] {
        let kindRawValue = kind.rawValue
        let rootFolders = (try? context.fetch(FetchDescriptor<StudyFolder>(
            predicate: #Predicate { $0.parent == nil && $0.contentKindRawValue == kindRawValue },
            sortBy: [SortDescriptor(\.name)]
        ))) ?? []

        var destinations: [(folder: StudyFolder, depth: Int)] = []
        func appendTree(of folder: StudyFolder, depth: Int) {
            if let movingFolder, folder.isWithin(movingFolder) { return }
            destinations.append((folder, depth))
            for subfolder in folder.sortedSubfolders {
                appendTree(of: subfolder, depth: depth + 1)
            }
        }
        rootFolders
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .forEach { appendTree(of: $0, depth: 0) }
        return destinations
    }
}

// MARK: - Cleanup

extension LibraryOrganizer {
    /// Removes activity rows older than `days` days (or all of them when `days` is nil). Returns the number removed.
    @MainActor
    @discardableResult
    static func deleteActivityHistory(olderThanDays days: Int?, in context: ModelContext, now: Date = .now, calendar: Calendar = .current) -> Int {
        let logs = (try? context.fetch(FetchDescriptor<StudyActivityLog>())) ?? []
        let cutoff = days.flatMap { calendar.date(byAdding: .day, value: -$0, to: calendar.startOfDay(for: now)) }
        let logsToDelete = logs.filter { log in cutoff.map { log.day < $0 } ?? true }
        logsToDelete.forEach(context.delete)
        return logsToDelete.count
    }

    /// Deletes study sets without cards and folders with nothing inside. Returns the number of items removed.
    @MainActor
    @discardableResult
    static func deleteEmptyItems(in context: ModelContext) -> Int {
        let emptySets = ((try? context.fetch(FetchDescriptor<StudySet>())) ?? []).filter { $0.cardList.isEmpty }
        emptySets.forEach(context.delete)
        try? context.save()
        var removedCount = emptySets.count
        // Repeat so a folder that only contained empty folders goes too.
        while true {
            let emptyFolders = ((try? context.fetch(FetchDescriptor<StudyFolder>())) ?? [])
                .filter(\.isEmpty)
            guard !emptyFolders.isEmpty else { break }
            emptyFolders.forEach(context.delete)
            try? context.save()
            removedCount += emptyFolders.count
        }
        return removedCount
    }
}
