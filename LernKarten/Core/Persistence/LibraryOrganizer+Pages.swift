import Foundation
import SwiftData

/// Pages: the same folder rules as study sets, plus sub-pages.
extension LibraryOrganizer {
    /// A new, empty page in `folder`, or as the last sub-page of `parentPage`.
    @MainActor
    @discardableResult
    static func createPage(title: String = "", icon: String = "", in destination: LibraryDestination, context: ModelContext) -> NotePage {
        let page = NotePage(title: title.trimmingCharacters(in: .whitespacesAndNewlines), icon: icon)
        context.insert(page)
        page.content = PageContent(blocks: [PageBlock()])
        place(page, at: destination)
        return page
    }

    /// Moves a page to the top level, into a folder, or under another page.
    static func move(_ page: NotePage, to destination: LibraryDestination) throws {
        if case .page(let parentPage) = destination, parentPage.isWithin(page) {
            throw MoveError.pageIntoItself
        }
        guard !currentLocation(of: page).isSame(as: destination) else { return }
        page.folder?.markAsUpdated()
        page.parentPage?.markAsUpdated()
        place(page, at: destination)
    }

    /// Where the page is now.
    static func currentLocation(of page: NotePage) -> LibraryDestination {
        if let parentPage = page.parentPage { return .page(parentPage) }
        return LibraryDestination(page.folder)
    }

    private static func place(_ page: NotePage, at destination: LibraryDestination) {
        switch destination {
        case .top:
            page.parentPage = nil
            page.folder = nil
        case .folder(let folder):
            page.parentPage = nil
            page.folder = folder
            folder.markAsUpdated()
        case .page(let parentPage):
            page.folder = nil
            page.position = (parentPage.childPageList.filter { $0 !== page }.map(\.position).max() ?? -1) + 1
            page.parentPage = parentPage
            parentPage.markAsUpdated()
        }
    }

    /// Deletes the page together with all its sub-pages.
    @MainActor
    static func deletePage(_ page: NotePage, context: ModelContext) {
        page.folder?.markAsUpdated()
        page.parentPage?.markAsUpdated()
        for childPage in page.childPageList {
            deletePage(childPage, context: context)
        }
        context.delete(page)
    }

    /// A copy of the page (with copies of its sub-pages) next to the original.
    @MainActor
    @discardableResult
    static func duplicate(_ page: NotePage, context: ModelContext) -> NotePage {
        let copy = copyTree(of: page, title: String(localized: "library.copyName \(page.displayTitle)", bundle: .appLanguage), context: context)
        place(copy, at: currentLocation(of: page))
        return copy
    }

    @MainActor
    private static func copyTree(of page: NotePage, title: String, context: ModelContext) -> NotePage {
        let copy = NotePage(title: title, icon: page.icon)
        context.insert(copy)
        var content = page.content
        content.blocks = content.blocks.map { block in
            var block = block
            block.id = UUID()
            return block
        }
        copy.content = content
        copy.linkedStudySet = page.linkedStudySet
        for child in page.sortedChildPages {
            let childCopy = copyTree(of: child, title: child.title, context: context)
            childCopy.position = child.position
            childCopy.parentPage = copy
        }
        return copy
    }

    /// Moves several page folders and pages. Items inside another selected folder or page move along with it.
    /// Folders can't go under a page, and nothing can go into itself: those are skipped and returned.
    @MainActor
    @discardableResult
    static func move(folders: [StudyFolder], pages: [NotePage], to destination: LibraryDestination) -> (movedCount: Int, skippedNames: [String]) {
        let topFolders = folders.filter { folder in !folders.contains { $0 !== folder && folder.isWithin($0) } }
        let loosePages = pages.filter { page in
            !pages.contains { $0 !== page && page.isWithin($0) } && !topFolders.contains { page.isWithin($0) }
        }
        var movedCount = 0
        var skippedNames: [String] = []
        for folder in topFolders {
            if case .page = destination {
                skippedNames.append(folder.name)
                continue
            }
            do {
                try move(folder, to: destination.folder)
                movedCount += 1
            } catch {
                skippedNames.append(folder.name)
            }
        }
        for page in loosePages {
            do {
                try move(page, to: destination)
                movedCount += 1
            } catch {
                skippedNames.append(page.displayTitle)
            }
        }
        return (movedCount, skippedNames)
    }

    /// Pages a page can be moved under, depth-first; the moving pages and their sub-pages are left out.
    @MainActor
    static func pageDestinations(excluding movingPages: [NotePage], context: ModelContext) -> [(page: NotePage, depth: Int)] {
        let allPages = (try? context.fetch(FetchDescriptor<NotePage>())) ?? []
        let topPages = allPages
            .filter { $0.parentPage == nil }
            .sorted { lhs, rhs in
                let lhsPath = (lhs.locationPath ?? "") + "/" + lhs.displayTitle
                let rhsPath = (rhs.locationPath ?? "") + "/" + rhs.displayTitle
                return lhsPath.localizedStandardCompare(rhsPath) == .orderedAscending
            }
        var result: [(page: NotePage, depth: Int)] = []
        func appendTree(of page: NotePage, depth: Int) {
            if movingPages.contains(where: { page.isWithin($0) }) { return }
            result.append((page, depth))
            page.sortedChildPages.forEach { appendTree(of: $0, depth: depth + 1) }
        }
        topPages.forEach { appendTree(of: $0, depth: 0) }
        return result
    }
}
