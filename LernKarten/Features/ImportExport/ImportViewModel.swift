import Foundation
import Observation
import SwiftData

enum ImportTarget {
    case newStudySet
    case existingStudySet(StudySet)
}

@MainActor
@Observable
final class ImportViewModel {
    static let previewCardLimit = 100

    let target: ImportTarget
    var title = ""
    var rawText = "" { didSet { reparse() } }
    var separators = CardSeparators.quizletDefault { didSet { reparse() } }
    var strategy: ImportStrategy = .merge
    var errorMessage: String?

    private(set) var parsedCards: [ParsedCard] = []

    init(target: ImportTarget) {
        self.target = target
        #if DEBUG
        if ScreenshotDemoData.isShowing(.importText) {
            title = "Alltag in Deutschland"
            rawText = ScreenshotDemoData.importSampleText
        }
        #endif
    }

    var isUpdatingExistingSet: Bool {
        if case .existingStudySet = target { return true }
        return false
    }

    var canImport: Bool {
        guard !parsedCards.isEmpty else { return false }
        return isUpdatingExistingSet || !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var previewCards: ArraySlice<ParsedCard> {
        parsedCards.prefix(Self.previewCardLimit)
    }

    func loadFile(at fileURL: URL) {
        do {
            rawText = try TextFileReader.readText(at: fileURL)
            if title.isEmpty {
                title = fileURL.deletingPathExtension().lastPathComponent
                    .replacingOccurrences(of: "_", with: " ")
            }
            if fileURL.pathExtension.lowercased() == "csv" {
                separators.termOption = .comma
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pasteFromClipboard() {
        if let clipboardText = Clipboard.text {
            rawText = clipboardText
        }
    }

    /// Writes the parsed cards and returns the affected study set.
    func performImport(in context: ModelContext) -> (studySet: StudySet, summary: ImportSummary) {
        switch target {
        case .newStudySet:
            let studySet = StudySetImporter.createStudySet(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                parsedCards: parsedCards,
                in: context
            )
            return (studySet, ImportSummary(addedCount: parsedCards.count))

        case .existingStudySet(let studySet):
            let summary = StudySetImporter.apply(parsedCards, to: studySet, strategy: strategy, in: context)
            return (studySet, summary)
        }
    }

    private func reparse() {
        parsedCards = CardTextParser.parse(rawText, separators: separators)
    }
}
