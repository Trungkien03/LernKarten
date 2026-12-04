import SwiftData
import SwiftUI

@main
struct LernKartenApp: App {
    private let modelContainer = ModelContainerFactory.makeContainer()

    @AppStorage(AppSettings.Keys.appearance) private var appearance = AppSettings.Defaults.appearance

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .preferredColorScheme(appearance.colorScheme)
                .onAppear {
                    SampleDataSeeder.seedIfNeeded(into: modelContainer.mainContext)
                    BundledContent.installPacksIfNeeded(into: modelContainer.mainContext)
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
                .preferredColorScheme(appearance.colorScheme)
        }
        .modelContainer(modelContainer)
        #endif
    }
}
