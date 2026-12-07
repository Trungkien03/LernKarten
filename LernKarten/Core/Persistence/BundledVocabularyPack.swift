import Foundation
import SwiftData

/// A ready-made folder of study sets shipped inside the app (e.g. "Tiếng Đức theo chủ đề").
struct BundledVocabularyPack: Decodable {
    struct StudySetContent: Decodable {
        let identifier: String
        let title: String
        let cards: [ParsedCard]
    }

    let folderName: String
    let folderIdentifier: String
    /// Raised when a pack gains sets or is renamed, so devices that installed an older version update it once.
    let version: Int?
    /// Names this pack's folder had in older versions; a folder still carrying one of them is renamed.
    let previousFolderNames: [String]?
    let studySets: [StudySetContent]
}

extension ParsedCard: Decodable {
    private enum CodingKeys: String, CodingKey {
        case term
        case definition
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            term: try container.decode(String.self, forKey: .term),
            definition: try container.decode(String.self, forKey: .definition)
        )
    }
}

/// Installs bundled packs once per device and knows how many cards each bundled set should have.
enum BundledContent {
    private static let packResourceNames = ["GermanByTopic"]
    private static let installedDefaultsKeyPrefix = "didInstallPack."

    static let packs: [BundledVocabularyPack] = packResourceNames.compactMap(loadPack)

    /// Expected card count of a bundled set, used to tell whether an iCloud copy has finished downloading.
    static func expectedCardCount(forSource sourceIdentifier: String) -> Int? {
        cards(forSource: sourceIdentifier)?.count
    }

    /// The cards of a bundled set in their original order, or `nil` for a set that was not bundled.
    static func cards(forSource sourceIdentifier: String) -> [ParsedCard]? {
        if sourceIdentifier == SampleDataSeeder.sampleSourceIdentifier {
            return SampleDataSeeder.sampleCards
        }
        return packs
            .lazy
            .flatMap(\.studySets)
            .first { $0.identifier == sourceIdentifier }?
            .cards
    }

    /// Adds each pack (or a newer version of it) the first time this device runs an app version that contains it.
    /// Sets and folders already present (for example synced from another device) are reused, not duplicated.
    @MainActor
    static func installPacksIfNeeded(into context: ModelContext, defaults: UserDefaults = .standard) {
        for pack in packs {
            let version = pack.version ?? 1
            let defaultsKey = installedDefaultsKeyPrefix + pack.folderIdentifier + (version > 1 ? ".v\(version)" : "")
            guard !defaults.bool(forKey: defaultsKey) else { continue }
            install(pack, into: context)
            defaults.set(true, forKey: defaultsKey)
        }
    }

    @MainActor
    @discardableResult
    static func install(_ pack: BundledVocabularyPack, into context: ModelContext) -> StudyFolder {
        let folderIdentifier = pack.folderIdentifier
        let existingFolder = try? context.fetch(FetchDescriptor<StudyFolder>(
            predicate: #Predicate { $0.sourceIdentifier == folderIdentifier }
        )).first
        // Keep a name the user chose; only replace the pack's own old name.
        if let existingFolder, pack.previousFolderNames?.contains(existingFolder.name) == true {
            existingFolder.name = pack.folderName
        }
        let folder = existingFolder ?? {
            let newFolder = LibraryOrganizer.createFolder(named: pack.folderName, in: nil, context: context)
            newFolder.sourceIdentifier = folderIdentifier
            return newFolder
        }()

        let existingSourceIdentifiers = Set(
            ((try? context.fetch(FetchDescriptor<StudySet>(predicate: #Predicate { $0.sourceIdentifier != nil }))) ?? [])
                .compactMap(\.sourceIdentifier)
        )
        for setContent in pack.studySets where !existingSourceIdentifiers.contains(setContent.identifier) {
            let studySet = StudySetImporter.createStudySet(title: setContent.title, parsedCards: setContent.cards, in: context)
            studySet.sourceIdentifier = setContent.identifier
            studySet.folder = folder
        }
        try? context.save()
        return folder
    }

    private static func loadPack(named resourceName: String) -> BundledVocabularyPack? {
        guard
            let fileURL = Bundle.main.url(forResource: resourceName, withExtension: "json"),
            let data = try? Data(contentsOf: fileURL)
        else { return nil }
        return try? JSONDecoder().decode(BundledVocabularyPack.self, from: data)
    }
}
