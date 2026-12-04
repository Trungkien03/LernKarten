import CoreTransferable
import SwiftData
import UniformTypeIdentifiers

/// Drag-and-drop payload for moving study sets and folders around the library.
struct LibraryItemTransfer: Codable, Transferable {
    enum Kind: String, Codable {
        case studySet
        case folder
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

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}
