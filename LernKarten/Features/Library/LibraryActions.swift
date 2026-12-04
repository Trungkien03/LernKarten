import Foundation

/// Everything a library row can ask the library screen to do.
/// Passed down the folder tree so nested rows don't need their own sheets.
struct LibraryActions {
    let createStudySet: (StudyFolder?) -> Void
    let importStudySet: (StudyFolder?) -> Void
    let createFolder: (StudyFolder?) -> Void
    let renameFolder: (StudyFolder) -> Void
    let moveFolder: (StudyFolder) -> Void
    let deleteFolder: (StudyFolder) -> Void
    let moveStudySet: (StudySet) -> Void
    let duplicateStudySet: (StudySet) -> Void
    let deleteStudySet: (StudySet) -> Void
    /// Returns whether anything was moved.
    let dropItems: ([LibraryItemTransfer], StudyFolder?) -> Bool
}
