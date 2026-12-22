import Foundation
import Testing
@testable import LernKarten

/// Localization keys are identifiers such as `library.newFolder`, never text in any language.
struct LocalizationTests {
    private static let languages = AppLanguage.supportedLanguageCodes

    /// Plain and plural strings of one language, as compiled into the app.
    private static func table(_ language: String) throws -> [String: Any] {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"), "Missing \(language).lproj")
        let bundle = try #require(Bundle(path: path))
        var table: [String: Any] = [:]
        for fileExtension in ["strings", "stringsdict"] {
            guard let url = bundle.url(forResource: "Localizable", withExtension: fileExtension) else { continue }
            let entries = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
            table.merge(entries) { _, new in new }
        }
        return table
    }

    /// `area.name`, optionally followed by the format specifiers of its values. Keys made only of
    /// specifiers and punctuation ("%lld / %lld") hold no words and are allowed.
    @Test func keysAreIdentifiers() throws {
        let identifier = /[a-z][A-Za-z0-9]*(\.[a-z][A-Za-z0-9]*)+( %(lld|@))*/
        for key in try Self.table("vi").keys where try identifier.wholeMatch(in: key) == nil {
            let words = key.replacing(/%(lld|@|%)/, with: "")
            let holdsText = words.contains { $0.isLetter }
            #expect(!holdsText, "\"\(key)\" is text, not an identifier")
        }
    }

    @Test(arguments: languages)
    func everyLanguageHasEveryKey(_ language: String) throws {
        let table = try Self.table(language)
        let allKeys = try Self.languages.reduce(into: Set<String>()) { $0.formUnion(try Self.table($1).keys) }
        #expect(allKeys.count > 500)
        #expect(allKeys.subtracting(table.keys).isEmpty)
        for (key, value) in table where key.contains(".") {
            #expect(value as? String != key, "\"\(key)\" shows its identifier in \(language)")
        }
    }
}
