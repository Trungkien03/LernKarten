import SwiftData
import SwiftUI

/// Adds the time spent on a study screen to today's activity log.
/// Pauses while the app is in the background; one visit counts for at most `maximumSessionDuration`
/// so a screen left open overnight does not inflate the charts.
private struct StudyTimeTrackingModifier: ViewModifier {
    static let maximumSessionDuration: TimeInterval = 45 * 60
    static let minimumSessionDuration: TimeInterval = 3

    let mode: StudyMode

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var sessionStartDate: Date?

    func body(content: Content) -> some View {
        content
            .onAppear { sessionStartDate = .now }
            .onDisappear { saveElapsedTime() }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    sessionStartDate = sessionStartDate ?? .now
                } else {
                    saveElapsedTime()
                }
            }
    }

    private func saveElapsedTime() {
        guard let sessionStartDate else { return }
        self.sessionStartDate = nil
        let elapsed = min(Date.now.timeIntervalSince(sessionStartDate), Self.maximumSessionDuration)
        guard elapsed >= Self.minimumSessionDuration else { return }
        StudyActivityLog.record(in: modelContext, mode: mode, seconds: elapsed)
    }
}

extension View {
    func tracksStudyTime(for mode: StudyMode) -> some View {
        modifier(StudyTimeTrackingModifier(mode: mode))
    }
}
