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
        case .append: String(localized: "Thêm vào cuối")
        case .merge: String(localized: "Cập nhật & thêm mới")
        case .replaceAll: String(localized: "Thay thế toàn bộ")
        }
    }

    var explanation: String {
        switch self {
        case .append: String(localized: "Tất cả thẻ được thêm vào cuối học phần.")
        case .merge: String(localized: "Thẻ trùng thuật ngữ sẽ được cập nhật định nghĩa (giữ tiến độ học), thẻ mới được thêm vào.")
        case .replaceAll: String(localized: "Xóa toàn bộ thẻ hiện có rồi thay bằng dữ liệu mới.")
        }
    }
}

struct ImportSummary: Equatable {
    var addedCount = 0
    var updatedCount = 0
    var removedCount = 0

    var description: String {
        var parts = [String(localized: "Thêm \(addedCount) thẻ")]
        if updatedCount > 0 { parts.append(String(localized: "cập nhật \(updatedCount) thẻ")) }
        if removedCount > 0 { parts.append(String(localized: "xóa \(removedCount) thẻ")) }
        return parts.joined(separator: ", ")
    }
}
