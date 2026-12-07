import SwiftData
import SwiftUI

@main
struct LernKartenApp: App {
    #if DEBUG
    /// Screenshot mode keeps its fake progress in memory, so it never touches (or syncs over) real study data.
    private let modelContainer = ModelContainerFactory.makeContainer(inMemory: ScreenshotDemoData.isEnabled)
    private let seedDefaults = ScreenshotDemoData.isEnabled ? ScreenshotDemoData.scratchDefaults : .standard
    #else
    private let modelContainer = ModelContainerFactory.makeContainer()
    private let seedDefaults = UserDefaults.standard
    #endif

    @AppStorage(AppSettings.Keys.appearance) private var appearance = AppSettings.Defaults.appearance
    @State private var languageController = LanguageController.shared

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .appLanguage(languageController)
                .preferredColorScheme(appearance.colorScheme)
                .onAppear {
                    ProgressMigration.migrateIfNeeded(in: modelContainer.mainContext, defaults: seedDefaults)
                    #if DEBUG
                    // The App Store build starts empty; the sample sets ship as import files in SampleData/.
                    // Only screenshot mode fills its in-memory store with them.
                    if ScreenshotDemoData.isEnabled {
                        SampleDataSeeder.seedIfNeeded(into: modelContainer.mainContext, defaults: seedDefaults)
                        BundledContent.installPacksIfNeeded(into: modelContainer.mainContext, defaults: seedDefaults)
                    }
                    ScreenshotDemoData.applyIfRequested(in: modelContainer.mainContext)
                    #if os(macOS)
                    ScreenshotWindowCapture.scheduleIfRequested()
                    #endif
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
