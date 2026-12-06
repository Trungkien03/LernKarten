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
        case .append: String(localized: "Thêm vào cuối", bundle: .appLanguage)
        case .merge: String(localized: "Cập nhật & thêm mới", bundle: .appLanguage)
        case .replaceAll: String(localized: "Thay thế toàn bộ", bundle: .appLanguage)
        }
    }

    var explanation: String {
        switch self {
        case .append: String(localized: "Tất cả thẻ được thêm vào cuối học phần.", bundle: .appLanguage)
        case .merge: String(localized: "Thẻ trùng thuật ngữ sẽ được cập nhật định nghĩa (giữ tiến độ học), thẻ mới được thêm vào.", bundle: .appLanguage)
        case .replaceAll: String(localized: "Xóa toàn bộ thẻ hiện có rồi thay bằng dữ liệu mới.", bundle: .appLanguage)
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
            return String(localized: "Đã tạo \(createdSetCount) học phần với \(addedCount) thẻ.", bundle: .appLanguage)
        }
        var parts = [String(localized: "Thêm \(addedCount) thẻ", bundle: .appLanguage)]
        if updatedCount > 0 { parts.append(String(localized: "cập nhật \(updatedCount) thẻ", bundle: .appLanguage)) }
        if removedCount > 0 { parts.append(String(localized: "xóa \(removedCount) thẻ", bundle: .appLanguage)) }
        return parts.joined(separator: ", ")
    }
}
