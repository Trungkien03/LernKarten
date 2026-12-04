import Foundation
import SwiftData

/// A ready-made folder of study sets shipped inside the app (e.g. "Deutschtrainer").
struct BundledVocabularyPack: Decodable {
    struct StudySetContent: Decodable {
        let identifier: String
        let title: String
        let cards: [ParsedCard]
    }

    let folderName: String
    let folderIdentifier: String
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
    private static let packResourceNames = ["Deutschtrainer"]
    private static let installedDefaultsKeyPrefix = "didInstallPack."

    static let packs: [BundledVocabularyPack] = packResourceNames.compactMap(loadPack)

    /// Expected card count of a bundled set, used to tell whether an iCloud copy has finished downloading.
    static func expectedCardCount(forSource sourceIdentifier: String) -> Int? {
        if sourceIdentifier == SampleDataSeeder.sampleSourceIdentifier {
            return SampleDataSeeder.sampleCardCount
        }
        return packs
            .lazy
            .flatMap(\.studySets)
            .first { $0.identifier == sourceIdentifier }?
            .cards.count
    }

    /// Adds each pack the first time this device runs a version that contains it.
    /// Sets and folders already present (for example synced from another device) are reused, not duplicated.
    @MainActor
    static func installPacksIfNeeded(into context: ModelContext, defaults: UserDefaults = .standard) {
        for pack in packs {
            let defaultsKey = installedDefaultsKeyPrefix + pack.folderIdentifier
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
