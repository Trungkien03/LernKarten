import Foundation

/// The two libraries the sidebar can show.
enum SidebarSection: String, CaseIterable, Identifiable {
    case studySets
    case pages

    var id: String { rawValue }

    var title: String {
        switch self {
        case .studySets: String(localized: "library.studySets", bundle: .appLanguage)
        case .pages: String(localized: "pages.title", bundle: .appLanguage)
        }
    }

    var systemImage: String {
        switch self {
        case .studySets: "rectangle.stack"
        case .pages: "doc.text"
        }
    }
}

/// What the sidebar has selected: the Review list, one study set or one page.
enum SidebarItem: Hashable {
    case review
    case studySet(StudySet)
    case page(NotePage)

    var page: NotePage? {
        if case .page(let page) = self { return page }
        return nil
    }

    var studySet: StudySet? {
        if case .studySet(let studySet) = self { return studySet }
        return nil
    }
}
