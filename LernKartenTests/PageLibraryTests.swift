import Foundation
import SwiftData
import Testing
@testable import LernKarten

@MainActor
struct PageLibraryTests {
    /// The container must outlive its context, so the test struct keeps it.
    private let container = ModelContainerFactory.makeContainer(inMemory: true)

    private func makeContext() -> ModelContext {
        container.mainContext
    }

    @Test func pageFoldersAreSeparateFromFlashcardFolders() {
        let context = makeContext()
        let setFolder = LibraryOrganizer.createFolder(named: "Vokabeln", in: nil, context: context)
        let pageFolder = LibraryOrganizer.createFolder(named: "Grammatik", in: nil, kind: .pages, context: context)
        let subfolder = LibraryOrganizer.createFolder(named: "A1", in: pageFolder, context: context)

        #expect(setFolder.contentKind == .studySets)
        #expect(subfolder.contentKind == .pages)
        #expect(LibraryOrganizer.moveDestinations(excluding: nil, context: context).map(\.folder.name) == ["Vokabeln"])
        #expect(LibraryOrganizer.moveDestinations(excluding: nil, kind: .pages, context: context).map(\.folder.name) == ["Grammatik", "A1"])
    }

    @Test func pagesNestAndCountInTheirFolder() throws {
        let context = makeContext()
        let folder = LibraryOrganizer.createFolder(named: "A1", in: nil, kind: .pages, context: context)
        let page = LibraryOrganizer.createPage(title: "Verben", in: .folder(folder), context: context)
        let first = LibraryOrganizer.createPage(title: "sein", in: .page(page), context: context)
        let second = LibraryOrganizer.createPage(title: "haben", in: .page(page), context: context)
        let deep = LibraryOrganizer.createPage(title: "Präteritum", in: .page(first), context: context)

        #expect(page.sortedChildPages.map(\.title) == ["sein", "haben"])
        #expect(first.position < second.position)
        #expect(folder.totalPageCount == 4)
        #expect(deep.effectiveFolder === folder)
        #expect(deep.locationPath == "A1 / Verben / sein")
        #expect(deep.isWithin(page))
        #expect(page.content.blocks.count == 1)
    }

    @Test func aPageCannotMoveUnderItself() throws {
        let context = makeContext()
        let parent = LibraryOrganizer.createPage(title: "Eltern", in: .top, context: context)
        let child = LibraryOrganizer.createPage(title: "Kind", in: .page(parent), context: context)

        #expect(throws: LibraryOrganizer.MoveError.pageIntoItself) { try LibraryOrganizer.move(parent, to: .page(child)) }
        #expect(throws: LibraryOrganizer.MoveError.pageIntoItself) { try LibraryOrganizer.move(parent, to: .page(parent)) }
        #expect(LibraryOrganizer.pageDestinations(excluding: [parent], context: context).isEmpty)

        let folder = LibraryOrganizer.createFolder(named: "Ordner", in: nil, kind: .pages, context: context)
        try LibraryOrganizer.move(child, to: .folder(folder))
        #expect(child.parentPage == nil)
        #expect(child.folder === folder)
        try LibraryOrganizer.move(child, to: .top)
        #expect(child.folder == nil)
    }

    @Test func deletingAPageFolderKeepsItsPages() throws {
        let context = makeContext()
        let parent = LibraryOrganizer.createFolder(named: "Cha", in: nil, kind: .pages, context: context)
        let doomed = LibraryOrganizer.createFolder(named: "Xóa", in: parent, context: context)
        let page = LibraryOrganizer.createPage(title: "Giữ lại", in: .folder(doomed), context: context)

        LibraryOrganizer.deleteFolder(doomed, context: context)
        try context.save()

        #expect(page.folder === parent)
        #expect(try context.fetch(FetchDescriptor<NotePage>()).count == 1)
    }

    @Test func deletingAPageDeletesItsSubpages() throws {
        let context = makeContext()
        let page = LibraryOrganizer.createPage(title: "Oben", in: .top, context: context)
        let child = LibraryOrganizer.createPage(title: "Mitte", in: .page(page), context: context)
        LibraryOrganizer.createPage(title: "Unten", in: .page(child), context: context)
        LibraryOrganizer.createPage(title: "Andere", in: .top, context: context)
        try context.save()

        LibraryOrganizer.deletePage(page, context: context)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<NotePage>()).map(\.title) == ["Andere"])
    }

    @Test func batchMoveSkipsWhatCannotMoveAndKeepsNestedItemsInPlace() throws {
        let context = makeContext()
        let folder = LibraryOrganizer.createFolder(named: "Ordner", in: nil, kind: .pages, context: context)
        let inner = LibraryOrganizer.createPage(title: "Drinnen", in: .folder(folder), context: context)
        let target = LibraryOrganizer.createPage(title: "Ziel", in: .top, context: context)
        let loose = LibraryOrganizer.createPage(title: "Lose", in: .top, context: context)
        let looseChild = LibraryOrganizer.createPage(title: "Lose Kind", in: .page(loose), context: context)

        let result = LibraryOrganizer.move(folders: [folder], pages: [inner, loose, looseChild, target], to: .page(target))

        // The folder can't go under a page, and "Ziel" can't go under itself.
        #expect(Set(result.skippedNames) == ["Ordner", "Ziel"])
        #expect(result.movedCount == 1)
        #expect(loose.parentPage === target)
        #expect(looseChild.parentPage === loose)
        #expect(inner.folder === folder)

        let second = LibraryOrganizer.createFolder(named: "Zweiter", in: nil, kind: .pages, context: context)
        let moved = LibraryOrganizer.move(folders: [folder], pages: [inner, loose], to: .folder(second))
        #expect(moved.skippedNames.isEmpty)
        #expect(folder.parent === second)
        #expect(inner.folder === folder)
        #expect(loose.folder === second)
        #expect(loose.parentPage == nil)
    }

    @Test func batchDeleteRemovesPagesAndFolders() throws {
        let context = makeContext()
        let folder = LibraryOrganizer.createFolder(named: "Ordner", in: nil, kind: .pages, context: context)
        let kept = LibraryOrganizer.createPage(title: "Bleibt", in: .folder(folder), context: context)
        let doomed = LibraryOrganizer.createPage(title: "Weg", in: .top, context: context)
        LibraryOrganizer.createPage(title: "Weg Kind", in: .page(doomed), context: context)
        try context.save()

        LibraryOrganizer.delete(folders: [folder], studySets: [], pages: [doomed], context: context)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<NotePage>()).map(\.title) == ["Bleibt"])
        #expect(kept.folder == nil)
        #expect(try context.fetch(FetchDescriptor<StudyFolder>()).isEmpty)
    }

    @Test func duplicatingCopiesBlocksAndSubpages() throws {
        let context = makeContext()
        let page = LibraryOrganizer.createPage(title: "Original", icon: "📘", in: .top, context: context)
        page.content = PageContent(blocks: [PageBlock(.heading1, text: "Präsens"), PageBlock(.bulletedList, text: "ich bin")])
        LibraryOrganizer.createPage(title: "Unterseite", in: .page(page), context: context)

        let copy = LibraryOrganizer.duplicate(page, context: context)

        #expect(copy.icon == "📘")
        #expect(copy.content.blocks.map(\.text) == page.content.blocks.map(\.text))
        #expect(Set(copy.content.blocks.map(\.id)).isDisjoint(with: page.content.blocks.map(\.id)))
        #expect(copy.childPageList.map(\.title) == ["Unterseite"])
        #expect(page.childPageList.count == 1)
    }

    @Test func emptyCleanupKeepsFoldersWithPages() throws {
        let context = makeContext()
        let folder = LibraryOrganizer.createFolder(named: "Notizen", in: nil, kind: .pages, context: context)
        LibraryOrganizer.createPage(title: "Seite", in: .folder(folder), context: context)
        LibraryOrganizer.createFolder(named: "Leer", in: nil, kind: .pages, context: context)
        try context.save()

        LibraryOrganizer.deleteEmptyItems(in: context)

        #expect(try context.fetch(FetchDescriptor<StudyFolder>()).map(\.name) == ["Notizen"])
    }

    @Test func searchTextFollowsContentAndTitle() {
        let context = makeContext()
        let page = LibraryOrganizer.createPage(title: "Dativ", in: .top, context: context)
        page.content = PageContent(blocks: [PageBlock(.text, text: "mit dem Bus")])
        #expect(page.searchText.contains("Dativ"))
        #expect(page.searchText.contains("mit dem Bus"))
    }
}

@MainActor
struct PageBackupTests {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("page-backup-\(UUID().uuidString)", isDirectory: true)
    }

    @Test func pagesSurviveABackupRoundTrip() throws {
        let sourceContainer = ModelContainerFactory.makeContainer(inMemory: true)
        let source = sourceContainer.mainContext
        let studySet = StudySet(title: "Lektion 1")
        source.insert(studySet)
        let setFolder = LibraryOrganizer.createFolder(named: "Vokabeln", in: nil, context: source)
        studySet.folder = setFolder
        let pageFolder = LibraryOrganizer.createFolder(named: "Grammatik", in: nil, kind: .pages, context: source)
        let page = LibraryOrganizer.createPage(title: "Verben", icon: "🇩🇪", in: .folder(pageFolder), context: source)
        var table = PageBlock(.table)
        table.table = TableContent(rows: [["", "sein"], ["ich", "bin"]], hasHeaderRow: true, hasHeaderColumn: true)
        page.content = PageContent(blocks: [
            PageBlock(.heading1, text: RichText(runs: [TextRun("Präsens", isItalic: true)])),
            PageBlock(.todo, text: "üben", isChecked: true),
            table,
        ])
        page.linkedStudySet = studySet
        let child = LibraryOrganizer.createPage(title: "sein", in: .page(page), context: source)
        child.position = 3.5
        try source.save()

        let resume = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: resume) }
        let data = try LibraryBackupService.encode(LibraryBackupService.makeBackup(from: source, resumeDirectory: resume))
        let backup = try LibraryBackupService.decode(data)
        #expect(backup.formatVersion == 1)
        #expect(backup.pageCount == 2)

        let targetContainer = ModelContainerFactory.makeContainer(inMemory: true)
        let target = targetContainer.mainContext
        let summary = try LibraryBackupService.restore(backup, into: target, replacingExisting: true, resumeDirectory: temporaryDirectory())

        #expect(summary.pageCount == 2)
        let pages = try target.fetch(FetchDescriptor<NotePage>())
        let restoredPage = try #require(pages.first { $0.title == "Verben" })
        let restoredChild = try #require(pages.first { $0.title == "sein" })
        #expect(restoredPage.icon == "🇩🇪")
        #expect(restoredPage.content == page.content)
        #expect(restoredPage.folder?.name == "Grammatik")
        #expect(restoredPage.folder?.contentKind == .pages)
        #expect(restoredPage.linkedStudySet?.title == "Lektion 1")
        #expect(restoredChild.parentPage === restoredPage)
        #expect(restoredChild.position == 3.5)
        #expect(restoredPage.createdAt == page.createdAt)
        let folders = try target.fetch(FetchDescriptor<StudyFolder>())
        #expect(folders.first { $0.name == "Vokabeln" }?.contentKind == .studySets)
    }

    /// A file written before pages existed: no "pages" key and no folder "contentKind".
    @Test func backupsWithoutPagesStillRestore() throws {
        let json = """
        {
          "activityLogs" : [],
          "exportedAt" : 700000000,
          "folders" : [ { "createdAt" : 700000000, "id" : "f1", "name" : "Deutsch", "updatedAt" : 700000000 } ],
          "formatVersion" : 1,
          "resumeSnapshots" : [],
          "studySets" : [ {
            "cards" : [ {
              "correctAnswerCount" : 0, "correctStreak" : 0, "definition" : "con chó", "flashcardAnswerCount" : 0,
              "flashcardViewCount" : 0, "id" : "c1", "incorrectAnswerCount" : 0, "isStarred" : false,
              "learnAnswerCount" : 0, "learnStageRawValue" : 0, "matchAnswerCount" : 0, "position" : 0,
              "term" : "der Hund", "testAnswerCount" : 0, "writeAnswerCount" : 0
            } ],
            "createdAt" : 700000000, "folderID" : "f1", "id" : "s1", "summary" : "", "title" : "Tiere", "updatedAt" : 700000000
          } ]
        }
        """
        let backup = try LibraryBackupService.decode(Data(json.utf8))
        #expect(backup.pages == nil)

        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let summary = try LibraryBackupService.restore(backup, into: context, replacingExisting: true, resumeDirectory: temporaryDirectory())

        #expect(summary == .init(folderCount: 1, studySetCount: 1, cardCount: 1, pageCount: 0))
        #expect(try context.fetch(FetchDescriptor<StudyFolder>()).first?.contentKind == .studySets)
        #expect(try context.fetch(FetchDescriptor<NotePage>()).isEmpty)
    }

    @Test func replacingTheLibraryRemovesExistingPages() throws {
        let container = ModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        LibraryOrganizer.createPage(title: "Alt", in: .top, context: context)
        try context.save()
        let empty = LibraryBackup(formatVersion: 1, exportedAt: .now, folders: [], studySets: [], activityLogs: [], resumeSnapshots: [])
        try LibraryBackupService.restore(empty, into: context, replacingExisting: true, resumeDirectory: temporaryDirectory())
        #expect(try context.fetch(FetchDescriptor<NotePage>()).isEmpty)
    }
}
