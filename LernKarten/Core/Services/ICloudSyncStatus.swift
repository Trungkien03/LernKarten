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
        case .checking: String(localized: "Đang kiểm tra…", bundle: .appLanguage)
        case .available: String(localized: "Đang bật", bundle: .appLanguage)
        case .signedOut: String(localized: "Chưa đăng nhập", bundle: .appLanguage)
        case .restricted: String(localized: "Bị hạn chế", bundle: .appLanguage)
        case .unavailable: String(localized: "Không khả dụng", bundle: .appLanguage)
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
