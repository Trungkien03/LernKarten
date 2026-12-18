import Foundation
import SwiftData

/// What a folder holds. Flashcard folders and page folders form two separate trees
/// that share this model and the same folder screens.
enum FolderContentKind: String, CaseIterable, Codable {
    /// Existing folders have an empty raw value, so they stay flashcard folders.
    case studySets = ""
    case pages
}

/// Groups study sets or pages — and other folders — so the library can be organised as a tree.
/// CloudKit-compatible: defaults everywhere, optional relationships.
@Model
final class StudyFolder {
    var name: String = ""
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    /// `nil` for folders at the top of the library.
    var parent: StudyFolder?
    /// Identifies a bundled folder (e.g. the German vocabulary pack) so copies made on different devices can be merged.
    var sourceIdentifier: String?
    /// `FolderContentKind`; empty = flashcard folder.
    var contentKindRawValue: String = ""

    @Relationship(deleteRule: .nullify, inverse: \StudyFolder.parent)
    var subfolders: [StudyFolder]? = []

    @Relationship(deleteRule: .nullify, inverse: \StudySet.folder)
    var studySets: [StudySet]? = []

    @Relationship(deleteRule: .nullify, inverse: \NotePage.folder)
    var pages: [NotePage]? = []

    init(name: String, parent: StudyFolder? = nil, contentKind: FolderContentKind = .studySets) {
        self.name = name
        self.parent = parent
        self.contentKindRawValue = contentKind.rawValue
    }
}

extension StudyFolder {
    var contentKind: FolderContentKind {
        get { FolderContentKind(rawValue: contentKindRawValue) ?? .studySets }
        set { contentKindRawValue = newValue.rawValue }
    }

    var pageList: [NotePage] { pages ?? [] }

    /// Top-level pages of this folder in title order.
    var sortedPages: [NotePage] {
        pageList.sorted { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }
    }

    /// Pages (sub-pages included) in this folder and every folder below it.
    var totalPageCount: Int {
        pageList.reduce(0) { $0 + $1.allPages.count } + subfolderList.reduce(0) { $0 + $1.totalPageCount }
    }

    /// Study sets or pages, depending on the kind of folder.
    var totalItemCount: Int {
        contentKind == .pages ? totalPageCount : totalStudySetCount
    }

    /// Nothing inside: no subfolders, study sets or pages.
    var isEmpty: Bool {
        subfolderList.isEmpty && studySetList.isEmpty && pageList.isEmpty
    }

    var subfolderList: [StudyFolder] { subfolders ?? [] }
    var studySetList: [StudySet] { studySets ?? [] }

    var sortedSubfolders: [StudyFolder] {
        subfolderList.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Natural title order, so "2 - …" comes before "10 - …".
    var sortedStudySets: [StudySet] {
        studySetList.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    /// Study sets in this folder and every folder below it.
    var allStudySets: [StudySet] {
        studySetList + subfolderList.flatMap(\.allStudySets)
    }

    /// Study sets in this folder and every folder below it.
    var totalStudySetCount: Int {
        studySetList.count + subfolderList.reduce(0) { $0 + $1.totalStudySetCount }
    }

    /// From the top-level folder down to the direct parent.
    var ancestors: [StudyFolder] {
        var ancestors: [StudyFolder] = []
        var currentFolder = parent
        while let folder = currentFolder, !ancestors.contains(where: { $0 === folder }) {
            ancestors.insert(folder, at: 0)
            currentFolder = folder.parent
        }
        return ancestors
    }

    /// "Tiếng Đức / A1 / Lektion 1" style breadcrumb.
    var path: String {
        (ancestors + [self]).map(\.name).joined(separator: " / ")
    }

    /// True when `self` is `folder` or lies somewhere inside it.
    func isWithin(_ folder: StudyFolder) -> Bool {
        self === folder || ancestors.contains { $0 === folder }
    }

    func markAsUpdated() {
        updatedAt = .now
    }
}
