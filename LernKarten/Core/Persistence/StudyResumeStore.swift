import Foundation

/// Remembers unfinished Learn, Write, Match and Test sessions on this device,
/// so leaving a mode and coming back continues where the user stopped.
///
/// Each session saves a small `Codable` snapshot per study source. Cards are referenced
/// by `StableID`, so a snapshot survives relaunches; cards deleted in the meantime are skipped.
enum StudyResumeStore {
    static func load<Snapshot: Decodable>(_ type: Snapshot.Type, mode: StudyMode, sourceKey: String) -> Snapshot? {
        guard let data = try? Data(contentsOf: fileURL(mode: mode, sourceKey: sourceKey)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<Snapshot: Encodable>(_ snapshot: Snapshot, mode: StudyMode, sourceKey: String) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: fileURL(mode: mode, sourceKey: sourceKey), options: .atomic)
    }

    static func clear(mode: StudyMode, sourceKey: String) {
        try? FileManager.default.removeItem(at: fileURL(mode: mode, sourceKey: sourceKey))
    }

    /// Forgets every unfinished session (used by storage management).
    static func clearAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    static var directory: URL {
        URL.applicationSupportDirectory.appendingPathComponent("StudyResume", isDirectory: true)
    }

    private static func fileURL(mode: StudyMode, sourceKey: String) -> URL {
        directory.appendingPathComponent("\(mode.rawValue)-\(sourceKey).json")
    }
}

/// Finds cards again from the IDs stored in a snapshot.
@MainActor
struct CardLookup {
    private let cardsByID: [String: Flashcard]

    init(_ cards: [Flashcard]) {
        var cardsByID: [String: Flashcard] = [:]
        for card in cards { cardsByID[StableID.string(for: card.persistentModelID)] = card }
        self.cardsByID = cardsByID
    }

    /// Cards for the given IDs, in the same order; missing (deleted) cards are dropped.
    func cards(for identifiers: [String]) -> [Flashcard] {
        identifiers.compactMap { cardsByID[$0] }
    }

    static func identifiers(of cards: [Flashcard]) -> [String] {
        cards.map { StableID.string(for: $0.persistentModelID) }
    }
}
