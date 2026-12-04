import SwiftUI
import UniformTypeIdentifiers

/// Wraps exported text so it can be saved with `.fileExporter`.
struct PlainTextDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText, .tabSeparatedText, .commaSeparatedText]

    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard
            let data = configuration.file.regularFileContents,
            let decodedText = String(data: data, encoding: .utf8)
        else { throw CocoaError(.fileReadCorruptFile) }
        text = decodedText
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
