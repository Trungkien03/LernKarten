import Foundation

/// What the sidebar has selected: the Review list or one study set.
enum SidebarItem: Hashable {
    case review
    case studySet(StudySet)

    var studySet: StudySet? {
        if case .studySet(let studySet) = self { return studySet }
        return nil
    }
}
