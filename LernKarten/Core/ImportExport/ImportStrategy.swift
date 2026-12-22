import Foundation

/// How imported cards are applied to an existing study set ("update import").
enum ImportStrategy: String, CaseIterable, Identifiable {
    /// Add every imported card at the end of the set.
    case append
    /// Update the definition of cards whose term already exists, add the rest.
    case merge
    /// Remove all current cards, then insert the imported ones.
    case replaceAll

    var id: String { rawValue }

    var title: String {
        switch self {
        case .append: String(localized: "import.strategy.append.title", bundle: .appLanguage)
        case .merge: String(localized: "import.strategy.merge.title", bundle: .appLanguage)
        case .replaceAll: String(localized: "import.strategy.replace.title", bundle: .appLanguage)
        }
    }

    var explanation: String {
        switch self {
        case .append: String(localized: "import.strategy.append.description", bundle: .appLanguage)
        case .merge: String(localized: "import.strategy.merge.description", bundle: .appLanguage)
        case .replaceAll: String(localized: "import.strategy.replace.description", bundle: .appLanguage)
        }
    }
}

struct ImportSummary: Equatable {
    var addedCount = 0
    var updatedCount = 0
    var removedCount = 0
    /// Study sets created by a multi-set import.
    var createdSetCount = 0

    var description: String {
        if createdSetCount > 1 {
            return String(localized: "import.summary.setsCreated \(createdSetCount) \(addedCount)", bundle: .appLanguage)
        }
        var parts = [String(localized: "import.summary.added \(addedCount)", bundle: .appLanguage)]
        if updatedCount > 0 { parts.append(String(localized: "import.summary.updated \(updatedCount)", bundle: .appLanguage)) }
        if removedCount > 0 { parts.append(String(localized: "import.summary.deleted \(removedCount)", bundle: .appLanguage)) }
        return parts.joined(separator: ", ")
    }
}
