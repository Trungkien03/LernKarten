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
        case .append: "Thêm vào cuối"
        case .merge: "Cập nhật & thêm mới"
        case .replaceAll: "Thay thế toàn bộ"
        }
    }

    var explanation: String {
        switch self {
        case .append: "Tất cả thẻ được thêm vào cuối học phần."
        case .merge: "Thẻ trùng thuật ngữ sẽ được cập nhật định nghĩa (giữ tiến độ học), thẻ mới được thêm vào."
        case .replaceAll: "Xóa toàn bộ thẻ hiện có rồi thay bằng dữ liệu mới."
        }
    }
}

struct ImportSummary: Equatable {
    var addedCount = 0
    var updatedCount = 0
    var removedCount = 0

    var description: String {
        var parts = ["Thêm \(addedCount) thẻ"]
        if updatedCount > 0 { parts.append("cập nhật \(updatedCount) thẻ") }
        if removedCount > 0 { parts.append("xóa \(removedCount) thẻ") }
        return parts.joined(separator: ", ")
    }
}
