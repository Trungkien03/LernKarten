import Foundation

/// A term / definition pair parsed from imported text, before it becomes a `Flashcard`.
struct ParsedCard: Equatable, Hashable {
    let term: String
    let definition: String
}
