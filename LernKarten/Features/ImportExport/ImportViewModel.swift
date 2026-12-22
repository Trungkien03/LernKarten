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
    /// Where new study sets go (`nil` = top of the library).
    let destinationFolder: StudyFolder?
    var title = ""
    /// With several sets: optional name of a new folder that holds them.
    var folderName = ""
    var rawText = "" { didSet { reparse() } }
    var separators = CardSeparators.quizletDefault { didSet { reparse() } }
    var strategy: ImportStrategy = .merge
    var errorMessage: String?

    private(set) var parsedSets: [ParsedStudySet] = []
    /// Every card in the text, across all sets.
    private(set) var parsedCards: [ParsedCard] = []

    init(target: ImportTarget, destinationFolder: StudyFolder? = nil) {
        self.target = target
        self.destinationFolder = destinationFolder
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

    /// The text has `# Title` lines, so it creates one study set per title.
    var isMultiSetImport: Bool {
        !isUpdatingExistingSet && parsedSets.contains { $0.title != nil }
    }

    var canImport: Bool {
        guard !parsedCards.isEmpty else { return false }
        return isUpdatingExistingSet || isMultiSetImport || !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Titles and cards of the sets that will be created.
    var plannedSets: [(title: String, cards: [ParsedCard])] {
        guard isMultiSetImport else {
            return [(title.trimmingCharacters(in: .whitespacesAndNewlines), parsedCards)]
        }
        return parsedSets.map { parsedSet in
            (parsedSet.title ?? String(localized: "import.untitledSet", bundle: .appLanguage), parsedSet.cards)
        }
    }

    var previewCards: ArraySlice<ParsedCard> {
        parsedCards.prefix(Self.previewCardLimit)
    }

    /// One file fills the text box; several files become one `# file name` section each,
    /// so every file turns into its own study set.
    func loadFiles(at fileURLs: [URL]) {
        guard fileURLs.count > 1 else {
            if let fileURL = fileURLs.first { loadFile(at: fileURL) }
            return
        }
        var sections: [(title: String, text: String)] = []
        var unreadableFiles: [String] = []
        for fileURL in fileURLs {
            do {
                sections.append((Self.title(forFile: fileURL), try TextFileReader.readText(at: fileURL)))
            } catch {
                unreadableFiles.append(fileURL.lastPathComponent)
            }
        }
        if fileURLs.allSatisfy({ $0.pathExtension.lowercased() == "csv" }) {
            separators.termOption = .comma
        }
        if separators.cardOption != .newLine {
            separators.cardOption = .newLine
        }
        rawText = MultiSetTextParser.combine(sections)
        if !unreadableFiles.isEmpty {
            errorMessage = String(localized: "import.error.unreadableFiles \(unreadableFiles.formatted(.list(type: .and)))", bundle: .appLanguage)
        }
    }

    private static func title(forFile fileURL: URL) -> String {
        fileURL.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
    }

    func loadFile(at fileURL: URL) {
        do {
            rawText = try TextFileReader.readText(at: fileURL)
            if title.isEmpty {
                title = Self.title(forFile: fileURL)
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

    /// Writes the parsed cards and returns the first affected study set.
    func performImport(in context: ModelContext) -> (studySet: StudySet, summary: ImportSummary, createdSetCount: Int) {
        switch target {
        case .newStudySet:
            var folder = destinationFolder
            let trimmedFolderName = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
            if isMultiSetImport, !trimmedFolderName.isEmpty {
                folder = LibraryOrganizer.createFolder(named: trimmedFolderName, in: destinationFolder, context: context)
            }
            let createdSets = plannedSets.map { plannedSet in
                let studySet = StudySetImporter.createStudySet(title: plannedSet.title, parsedCards: plannedSet.cards, in: context)
                LibraryOrganizer.move(studySet, to: folder)
                return studySet
            }
            return (createdSets[0], ImportSummary(addedCount: parsedCards.count), createdSets.count)

        case .existingStudySet(let studySet):
            let summary = StudySetImporter.apply(parsedCards, to: studySet, strategy: strategy, in: context)
            return (studySet, summary, 0)
        }
    }

    private func reparse() {
        parsedSets = MultiSetTextParser.parse(rawText, separators: separators)
        parsedCards = parsedSets.flatMap(\.cards)
    }
}
