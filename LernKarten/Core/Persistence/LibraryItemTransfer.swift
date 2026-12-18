import CoreTransferable
import SwiftData
import UniformTypeIdentifiers

/// Drag-and-drop payload for moving study sets, pages and folders around the library.
struct LibraryItemTransfer: Codable, Transferable {
    enum Kind: String, Codable {
        case studySet
        case folder
        case page
    }

    let kind: Kind
    let modelIdentifier: PersistentIdentifier

    init(_ studySet: StudySet) {
        kind = .studySet
        modelIdentifier = studySet.persistentModelID
    }

    init(_ folder: StudyFolder) {
        kind = .folder
        modelIdentifier = folder.persistentModelID
    }

    init(_ page: NotePage) {
        kind = .page
        modelIdentifier = page.persistentModelID
    }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}
