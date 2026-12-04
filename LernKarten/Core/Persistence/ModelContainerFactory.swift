import SwiftData

enum ModelContainerFactory {
    static let schema = Schema([StudySet.self, Flashcard.self])

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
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
