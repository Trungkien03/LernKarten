import CloudKit
import SwiftUI

/// Whether this device can sync through iCloud, for display in Settings.
enum ICloudSyncStatus: Equatable {
    case checking
    case available
    case signedOut
    case restricted
    case unavailable

    var title: String {
        switch self {
        case .checking: "Đang kiểm tra…"
        case .available: "Đang bật"
        case .signedOut: "Chưa đăng nhập"
        case .restricted: "Bị hạn chế"
        case .unavailable: "Không khả dụng"
        }
    }

    var systemImage: String {
        switch self {
        case .checking: "icloud"
        case .available: "checkmark.icloud"
        case .signedOut, .restricted: "icloud.slash"
        case .unavailable: "exclamationmark.icloud"
        }
    }

    var tintColor: Color {
        switch self {
        case .available: .green
        case .checking: .secondary
        case .signedOut, .restricted, .unavailable: .orange
        }
    }

    static func current() async -> ICloudSyncStatus {
        let container = CKContainer(identifier: ModelContainerFactory.cloudKitContainerIdentifier)
        guard let accountStatus = try? await container.accountStatus() else { return .unavailable }
        switch accountStatus {
        case .available: return .available
        case .noAccount: return .signedOut
        case .restricted: return .restricted
        default: return .unavailable
        }
    }
}
