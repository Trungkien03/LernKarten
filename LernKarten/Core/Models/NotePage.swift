import Foundation
import SwiftData

/// A Notion-style page of notes: a title, an emoji icon and a list of blocks.
/// Pages live in page folders and can contain sub-pages.
///
/// CloudKit-compatible: every stored property has a default value and every relationship is optional.
/// The blocks are stored together as JSON in `contentData`, so a page always syncs as one piece.
@Model
final class NotePage {
    var title: String = ""
    /// An emoji; empty means the default page symbol.
    var icon: String = ""
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    /// Order among the sub-pages of the same parent.
    var position: Double = 0
    /// JSON of `PageContent`.
    var contentData: Data = Data()
    /// Title and block text without formatting, for search.
    var searchText: String = ""
    /// The folder of a top-level page; `nil` for sub-pages and pages at the top of the library.
    var folder: StudyFolder?
    /// `nil` unless this is a sub-page.
    var parentPage: NotePage?
    /// A study set the notes belong to (e.g. the vocabulary of the same lesson).
    var linkedStudySet: StudySet?

    @Relationship(deleteRule: .cascade, inverse: \NotePage.parentPage)
    var childPages: [NotePage]? = []

    init(title: String = "", icon: String = "", createdAt: Date = .now) {
        self.title = title
        self.icon = icon
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }
}

extension NotePage {
    static let defaultSystemImage = "doc.text"

    var childPageList: [NotePage] { childPages ?? [] }

    var sortedChildPages: [NotePage] {
        childPageList.sorted { $0.position != $1.position ? $0.position < $1.position : $0.createdAt < $1.createdAt }
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Không có tiêu đề", bundle: .appLanguage) : trimmed
    }

    var content: PageContent {
        get { PageContent.decode(contentData) }
        set {
            contentData = newValue.encoded()
            searchText = ([title] + newValue.blocks.map(\.plainText)).filter { !$0.isEmpty }.joined(separator: "\n")
        }
    }

    /// From the top-level page down to the direct parent.
    var ancestorPages: [NotePage] {
        var ancestors: [NotePage] = []
        var current = parentPage
        while let page = current, !ancestors.contains(where: { $0 === page }) {
            ancestors.insert(page, at: 0)
            current = page.parentPage
        }
        return ancestors
    }

    /// The folder of the top-level page this page belongs to.
    var effectiveFolder: StudyFolder? {
        (ancestorPages.first ?? self).folder
    }

    /// True when `self` is `page` or one of its sub-pages (at any depth).
    func isWithin(_ page: NotePage) -> Bool {
        self === page || ancestorPages.contains { $0 === page }
    }

    /// True when the page sits inside `folder`, directly or through parent pages / subfolders.
    func isWithin(_ folder: StudyFolder) -> Bool {
        effectiveFolder?.isWithin(folder) ?? false
    }

    /// This page and every sub-page below it.
    var allPages: [NotePage] {
        [self] + childPageList.flatMap(\.allPages)
    }

    /// "Thư mục / Trang cha" style breadcrumb.
    var locationPath: String? {
        let parts = (effectiveFolder.map { $0.ancestors.map(\.name) + [$0.name] } ?? []) + ancestorPages.map(\.displayTitle)
        return parts.isEmpty ? nil : parts.joined(separator: " / ")
    }

    func markAsUpdated() {
        updatedAt = .now
    }
}
