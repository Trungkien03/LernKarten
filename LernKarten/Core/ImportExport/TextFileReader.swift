import Foundation

/// Reads a user-selected text file, handling security-scoped access and common encodings.
enum TextFileReader {
    enum ReadError: LocalizedError {
        case accessDenied
        case unsupportedEncoding

        var errorDescription: String? {
            switch self {
            case .accessDenied: String(localized: "Không có quyền đọc tệp này.", bundle: .appLanguage)
            case .unsupportedEncoding: String(localized: "Không đọc được nội dung tệp (bảng mã không được hỗ trợ).", bundle: .appLanguage)
            }
        }
    }

    static func readText(at fileURL: URL) throws -> String {
        let isAccessGranted = fileURL.startAccessingSecurityScopedResource()
        defer {
            if isAccessGranted { fileURL.stopAccessingSecurityScopedResource() }
        }

        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw ReadError.accessDenied
        }

        let candidateEncodings: [String.Encoding] = [.utf8, .utf16, .windowsCP1252, .isoLatin1]
        for encoding in candidateEncodings {
            if let text = String(data: data, encoding: encoding) {
                return text
            }
        }
        throw ReadError.unsupportedEncoding
    }
}
