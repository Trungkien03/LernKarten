import SwiftData
import SwiftUI

@main
struct LernKartenApp: App {
    private let modelContainer = ModelContainerFactory.makeContainer()

    @AppStorage(AppSettings.Keys.appearance) private var appearance = AppSettings.Defaults.appearance
    @State private var languageController = LanguageController.shared

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .appLanguage(languageController)
                .preferredColorScheme(appearance.colorScheme)
                .onAppear {
                    SampleDataSeeder.seedIfNeeded(into: modelContainer.mainContext)
                    BundledContent.installPacksIfNeeded(into: modelContainer.mainContext)
                    ProgressMigration.migrateIfNeeded(in: modelContainer.mainContext)
                    #if DEBUG
                    ScreenshotDemoData.applyIfRequested(in: modelContainer.mainContext)
                    #endif
                }
        }
        .modelContainer(modelContainer)
        .commands { StudyCommands() }
        #if os(macOS)
        .defaultSize(width: 1100, height: 760)
        .windowResizability(.contentMinSize)
        #endif

        #if os(macOS)
        Settings {
            SettingsView(showsDoneButton: false)
                .appLanguage(languageController)
                .preferredColorScheme(appearance.colorScheme)
        }
        .modelContainer(modelContainer)
        #endif
    }
}
