import Foundation
import SwiftData

/// A full copy of the library: folders, study sets, cards with all their progress, study history,
/// pages of notes, and the unfinished Learn / Spell / Match / Test sessions of this device.
///
/// Still format 1: pages and the folder kind were added as optional fields, so backups made before
/// pages existed restore as before, and older app versions simply skip the pages.
///
/// Used to move a library between iCloud environments or accounts, where sync cannot carry it.
struct LibraryBackup: Codable, Equatable {
    static let currentFormatVersion = 1

    var formatVersion: Int
    var exportedAt: Date
    var folders: [Folder]
    var studySets: [StudySetRecord]
    var activityLogs: [ActivityLog]
    /// Files from `StudyResumeStore`; card and set identifiers inside are mapped to the new ones on restore.
    var resumeSnapshots: [ResumeSnapshot]
    /// `nil` in backups made before pages existed.
    var pages: [PageRecord]?

    struct Folder: Codable, Equatable {
        var id: String
        var name: String
        var createdAt: Date
        var updatedAt: Date
        var parentID: String?
        var sourceIdentifier: String?
        /// `FolderContentKind` raw value; `nil` (older backups) means a flashcard folder.
        var contentKind: String?
    }

    struct PageRecord: Codable, Equatable {
        var id: String
        var title: String
        var icon: String
        var createdAt: Date
        var updatedAt: Date
        var position: Double
        var folderID: String?
        var parentPageID: String?
        var linkedStudySetID: String?
        var content: PageContent
    }

    struct StudySetRecord: Codable, Equatable {
        var id: String
        var title: String
        var summary: String
        var createdAt: Date
        var updatedAt: Date
        var bestMatchDuration: Double?
        var sourceIdentifier: String?
        var folderID: String?
        var flashcardLastPosition: Int?
        var flashcardShuffleSeed: Int?
        var flashcardLastStudiedAt: Date?
        var cards: [Card]
    }

    struct Card: Codable, Equatable {
        var id: String
        var term: String
        var definition: String
        var position: Int
        var isStarred: Bool
        var learnStageRawValue: Int
        var correctAnswerCount: Int
        var incorrectAnswerCount: Int
        var lastStudiedAt: Date?
        var flashcardViewedAt: Date?
        var flashcardViewCount: Int
        var correctStreak: Int
        var firstStudiedAt: Date?
        var flashcardAnswerCount: Int
        var learnAnswerCount: Int
        var writeAnswerCount: Int
        var matchAnswerCount: Int
        var testAnswerCount: Int
    }

    struct ActivityLog: Codable, Equatable {
        var day: Date
        var modeRawValue: String
        var answerCount: Int
        var correctAnswerCount: Int
        var viewedCardCount: Int
        var studySeconds: Double
    }

    struct ResumeSnapshot: Codable, Equatable {
        var fileName: String
        var contents: String
    }

    var cardCount: Int { studySets.reduce(0) { $0 + $1.cards.count } }
    var pageCount: Int { pages?.count ?? 0 }
}

enum LibraryBackupError: LocalizedError {
    case unsupportedFormat(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let version):
            String(localized: "Tệp sao lưu được tạo bởi phiên bản mới hơn (định dạng \(version)). Hãy cập nhật ứng dụng.", bundle: .appLanguage)
        }
    }
}

/// Creates and restores `LibraryBackup`s.
enum LibraryBackupService {
    // MARK: - Encoding

    /// Dates keep their full precision, so restored progress compares equal to the original.
    static func encode(_ backup: LibraryBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> LibraryBackup {
        let backup = try JSONDecoder().decode(LibraryBackup.self, from: data)
        guard backup.formatVersion <= LibraryBackup.currentFormatVersion else {
            throw LibraryBackupError.unsupportedFormat(backup.formatVersion)
        }
        return backup
    }

    static func suggestedFileName(date: Date = .now) -> String {
        "LernKarten-Backup-\(date.formatted(.iso8601.year().month().day()))"
    }

    // MARK: - Export

    @MainActor
    static func makeBackup(from context: ModelContext, resumeDirectory: URL = StudyResumeStore.directory) throws -> LibraryBackup {
        // Unsaved models only have temporary identifiers, which resume snapshots never refer to.
        try context.save()

        let folders = try context.fetch(FetchDescriptor<StudyFolder>())
        let studySets = try context.fetch(FetchDescriptor<StudySet>())
        let logs = try context.fetch(FetchDescriptor<StudyActivityLog>())
        let pages = try context.fetch(FetchDescriptor<NotePage>())

        return LibraryBackup(
            formatVersion: LibraryBackup.currentFormatVersion,
            exportedAt: .now,
            folders: folders.map { folder in
                LibraryBackup.Folder(
                    id: id(of: folder),
                    name: folder.name,
                    createdAt: folder.createdAt,
                    updatedAt: folder.updatedAt,
                    parentID: folder.parent.map(id(of:)),
                    sourceIdentifier: folder.sourceIdentifier,
                    contentKind: folder.contentKind == .studySets ? nil : folder.contentKindRawValue
                )
            }
            .sorted { $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.name < $1.name },
            studySets: studySets.map(record(for:))
                .sorted { $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.title < $1.title },
            activityLogs: logs.map { log in
                LibraryBackup.ActivityLog(
                    day: log.day,
                    modeRawValue: log.modeRawValue,
                    answerCount: log.answerCount,
                    correctAnswerCount: log.correctAnswerCount,
                    viewedCardCount: log.viewedCardCount,
                    studySeconds: log.studySeconds
                )
            }
            .sorted { $0.day != $1.day ? $0.day < $1.day : $0.modeRawValue < $1.modeRawValue },
            resumeSnapshots: resumeSnapshots(in: resumeDirectory),
            pages: pages.map { page in
                LibraryBackup.PageRecord(
                    id: id(of: page),
                    title: page.title,
                    icon: page.icon,
                    createdAt: page.createdAt,
                    updatedAt: page.updatedAt,
                    position: page.position,
                    folderID: page.folder.map(id(of:)),
                    parentPageID: page.parentPage.map(id(of:)),
                    linkedStudySetID: page.linkedStudySet.map(id(of:)),
                    content: page.content
                )
            }
            .sorted { $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.title < $1.title }
        )
    }

    private static func record(for studySet: StudySet) -> LibraryBackup.StudySetRecord {
        LibraryBackup.StudySetRecord(
            id: id(of: studySet),
            title: studySet.title,
            summary: studySet.summary,
            createdAt: studySet.createdAt,
            updatedAt: studySet.updatedAt,
            bestMatchDuration: studySet.bestMatchDuration,
            sourceIdentifier: studySet.sourceIdentifier,
            folderID: studySet.folder.map(id(of:)),
            flashcardLastPosition: studySet.flashcardLastPosition,
            flashcardShuffleSeed: studySet.flashcardShuffleSeed,
            flashcardLastStudiedAt: studySet.flashcardLastStudiedAt,
            cards: studySet.orderedCards.map { card in
                LibraryBackup.Card(
                    id: id(of: card),
                    term: card.term,
                    definition: card.definition,
                    position: card.position,
                    isStarred: card.isStarred,
                    learnStageRawValue: card.learnStageRawValue,
                    correctAnswerCount: card.correctAnswerCount,
                    incorrectAnswerCount: card.incorrectAnswerCount,
                    lastStudiedAt: card.lastStudiedAt,
                    flashcardViewedAt: card.flashcardViewedAt,
                    flashcardViewCount: card.flashcardViewCount,
                    correctStreak: card.correctStreak,
                    firstStudiedAt: card.firstStudiedAt,
                    flashcardAnswerCount: card.flashcardAnswerCount,
                    learnAnswerCount: card.learnAnswerCount,
                    writeAnswerCount: card.writeAnswerCount,
                    matchAnswerCount: card.matchAnswerCount,
                    testAnswerCount: card.testAnswerCount
                )
            }
        )
    }

    private static func resumeSnapshots(in directory: URL) -> [LibraryBackup.ResumeSnapshot] {
        let fileNames = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return fileNames
            .filter { $0.hasSuffix(".json") }
            .sorted()
            .compactMap { fileName in
                guard let contents = try? String(contentsOf: directory.appendingPathComponent(fileName), encoding: .utf8) else { return nil }
                return LibraryBackup.ResumeSnapshot(fileName: fileName, contents: contents)
            }
    }

    // MARK: - Restore

    struct RestoreSummary: Equatable {
        var folderCount: Int
        var studySetCount: Int
        var cardCount: Int
        var pageCount = 0
    }

    /// Adds the backup to the library. With `replacingExisting`, everything already in the library
    /// (and every unfinished session) is deleted first, so the library ends up exactly like the backup.
    @MainActor
    @discardableResult
    static func restore(
        _ backup: LibraryBackup,
        into context: ModelContext,
        replacingExisting: Bool,
        resumeDirectory: URL = StudyResumeStore.directory
    ) throws -> RestoreSummary {
        if replacingExisting {
            try context.fetch(FetchDescriptor<StudySet>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<StudyFolder>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<StudyActivityLog>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<NotePage>()).forEach(context.delete)
            try? FileManager.default.removeItem(at: resumeDirectory)
        }

        var foldersByID: [String: StudyFolder] = [:]
        for record in backup.folders {
            let folder = StudyFolder(name: record.name)
            folder.createdAt = record.createdAt
            folder.updatedAt = record.updatedAt
            folder.sourceIdentifier = record.sourceIdentifier
            folder.contentKindRawValue = record.contentKind ?? FolderContentKind.studySets.rawValue
            context.insert(folder)
            foldersByID[record.id] = folder
        }
        for record in backup.folders {
            foldersByID[record.id]?.parent = record.parentID.flatMap { foldersByID[$0] }
        }

        var restoredModels: [(oldID: String, model: any PersistentModel)] = []
        var studySetsByID: [String: StudySet] = [:]
        for record in backup.studySets {
            let studySet = StudySet(title: record.title, summary: record.summary, createdAt: record.createdAt, sourceIdentifier: record.sourceIdentifier)
            studySet.updatedAt = record.updatedAt
            studySet.bestMatchDuration = record.bestMatchDuration
            studySet.folder = record.folderID.flatMap { foldersByID[$0] }
            studySet.flashcardLastPosition = record.flashcardLastPosition
            studySet.flashcardShuffleSeed = record.flashcardShuffleSeed
            studySet.flashcardLastStudiedAt = record.flashcardLastStudiedAt
            context.insert(studySet)
            restoredModels.append((record.id, studySet))
            studySetsByID[record.id] = studySet

            for cardRecord in record.cards {
                let card = Flashcard(term: cardRecord.term, definition: cardRecord.definition, position: cardRecord.position, isStarred: cardRecord.isStarred)
                card.learnStageRawValue = cardRecord.learnStageRawValue
                card.correctAnswerCount = cardRecord.correctAnswerCount
                card.incorrectAnswerCount = cardRecord.incorrectAnswerCount
                card.lastStudiedAt = cardRecord.lastStudiedAt
                card.flashcardViewedAt = cardRecord.flashcardViewedAt
                card.flashcardViewCount = cardRecord.flashcardViewCount
                card.correctStreak = cardRecord.correctStreak
                card.firstStudiedAt = cardRecord.firstStudiedAt
                card.flashcardAnswerCount = cardRecord.flashcardAnswerCount
                card.learnAnswerCount = cardRecord.learnAnswerCount
                card.writeAnswerCount = cardRecord.writeAnswerCount
                card.matchAnswerCount = cardRecord.matchAnswerCount
                card.testAnswerCount = cardRecord.testAnswerCount
                context.insert(card)
                card.studySet = studySet
                restoredModels.append((cardRecord.id, card))
            }
        }

        for record in backup.activityLogs {
            let log = StudyActivityLog(day: record.day, mode: .flashcards)
            log.modeRawValue = record.modeRawValue
            log.answerCount = record.answerCount
            log.correctAnswerCount = record.correctAnswerCount
            log.viewedCardCount = record.viewedCardCount
            log.studySeconds = record.studySeconds
            context.insert(log)
        }

        var pagesByID: [String: NotePage] = [:]
        for record in backup.pages ?? [] {
            let page = NotePage(title: record.title, icon: record.icon, createdAt: record.createdAt)
            context.insert(page)
            page.content = record.content
            page.updatedAt = record.updatedAt
            page.position = record.position
            page.folder = record.folderID.flatMap { foldersByID[$0] }
            page.linkedStudySet = record.linkedStudySetID.flatMap { studySetsByID[$0] }
            pagesByID[record.id] = page
        }
        for record in backup.pages ?? [] {
            pagesByID[record.id]?.parentPage = record.parentPageID.flatMap { pagesByID[$0] }
        }

        // Saving gives the new models their permanent identifiers.
        try context.save()

        var newIDsByOldID: [String: String] = [:]
        for (oldID, model) in restoredModels {
            newIDsByOldID[oldID] = StableID.string(for: model.persistentModelID)
        }
        restoreResumeSnapshots(backup.resumeSnapshots, newIDsByOldID: newIDsByOldID, into: resumeDirectory)

        return RestoreSummary(folderCount: backup.folders.count, studySetCount: backup.studySets.count, cardCount: backup.cardCount, pageCount: backup.pageCount)
    }

    private static func restoreResumeSnapshots(_ snapshots: [LibraryBackup.ResumeSnapshot], newIDsByOldID: [String: String], into directory: URL) {
        guard !snapshots.isEmpty else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for snapshot in snapshots {
            guard
                let data = snapshot.contents.data(using: .utf8),
                let json = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
                let mappedData = try? JSONSerialization.data(withJSONObject: replacingIDs(in: json, using: newIDsByOldID), options: [.fragmentsAllowed])
            else { continue }
            let fileName = mappedFileName(snapshot.fileName, using: newIDsByOldID)
            // A set that is not in the backup any more has nothing to resume.
            guard let fileName else { continue }
            try? mappedData.write(to: directory.appendingPathComponent(fileName), options: .atomic)
        }
    }

    /// `learn-set-<old id>.json` → `learn-set-<new id>.json`; `nil` when the set is unknown.
    static func mappedFileName(_ fileName: String, using newIDsByOldID: [String: String]) -> String? {
        guard let range = fileName.range(of: "-set-") else { return fileName }
        let oldID = fileName[range.upperBound...].replacingOccurrences(of: ".json", with: "")
        guard let newID = newIDsByOldID[oldID] else { return nil }
        return fileName[..<range.upperBound] + newID + ".json"
    }

    /// Replaces every string value that is a known old identifier. Card identifiers only ever appear as values.
    static func replacingIDs(in json: Any, using newIDsByOldID: [String: String]) -> Any {
        switch json {
        case let string as String:
            return newIDsByOldID[string] ?? string
        case let array as [Any]:
            return array.map { replacingIDs(in: $0, using: newIDsByOldID) }
        case let dictionary as [String: Any]:
            return dictionary.mapValues { replacingIDs(in: $0, using: newIDsByOldID) }
        default:
            return json
        }
    }

    private static func id(of model: some PersistentModel) -> String {
        StableID.string(for: model.persistentModelID)
    }
}
