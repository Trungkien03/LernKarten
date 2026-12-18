import OSLog
import SwiftData

enum ModelContainerFactory {
    static let schema = Schema([StudyFolder.self, StudySet.self, Flashcard.self, StudyActivityLog.self, NotePage.self])
    /// iCloud container shared by the iOS, iPadOS and macOS apps (same Apple ID ⇒ same data).
    static let cloudKitContainerIdentifier = "iCloud.com.trungkien.LernKarten"

    private static let logger = Logger(subsystem: "com.trungkien.LernKarten", category: "Persistence")

    /// Syncs through the user's private iCloud database. Falls back to a local-only store
    /// when CloudKit cannot be used (e.g. an unsigned build), so the app always launches.
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        if inMemory {
            return makeContainer(configuration: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        }

        let cloudConfiguration = ModelConfiguration(schema: schema, cloudKitDatabase: .private(cloudKitContainerIdentifier))
        do {
            return try ModelContainer(for: schema, configurations: [cloudConfiguration])
        } catch {
            logger.error("iCloud sync unavailable, using local store: \(error.localizedDescription)")
            return makeContainer(configuration: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
        }
    }

    private static func makeContainer(configuration: ModelConfiguration) -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Không thể khởi tạo cơ sở dữ liệu: \(error)")
        }
    }

    /// An in-memory container pre-filled with sample data, for SwiftUI previews.
    @MainActor
    static let preview: ModelContainer = {
        let container = makeContainer(inMemory: true)
        SampleDataSeeder.insertSampleSet(into: container.mainContext)
        return container
    }()
}
