import Foundation
import SwiftData

/// Creates, moves and deletes folders, and files study sets into them.
enum LibraryOrganizer {
    enum MoveError: LocalizedError, Equatable {
        case folderIntoItself

        var errorDescription: String? {
            switch self {
            case .folderIntoItself: String(localized: "Không thể chuyển thư mục vào chính nó hoặc thư mục con của nó.", bundle: .appLanguage)
            }
        }
    }

    @MainActor
    @discardableResult
    static func createFolder(named name: String, in parentFolder: StudyFolder?, context: ModelContext) -> StudyFolder {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = StudyFolder(name: trimmedName.isEmpty ? String(localized: "Thư mục mới", bundle: .appLanguage) : trimmedName)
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
        for studySet in folder.studySetList {
            studySet.folder = parentFolder
        }
        for subfolder in folder.subfolderList {
            subfolder.parent = parentFolder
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
        context.delete(folder)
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
    static func moveDestinations(excluding movingFolder: StudyFolder?, context: ModelContext) -> [(folder: StudyFolder, depth: Int)] {
        let rootFolders = (try? context.fetch(FetchDescriptor<StudyFolder>(
            predicate: #Predicate { $0.parent == nil },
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
                .filter { $0.subfolderList.isEmpty && $0.studySetList.isEmpty }
            guard !emptyFolders.isEmpty else { break }
            emptyFolders.forEach(context.delete)
            try? context.save()
            removedCount += emptyFolders.count
        }
        return removedCount
    }
}
