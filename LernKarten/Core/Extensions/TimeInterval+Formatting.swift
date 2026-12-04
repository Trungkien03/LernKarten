import Foundation

extension TimeInterval {
    /// Formats a duration as `12.3 giây` or `1:05.2`.
    var stopwatchText: String {
        let totalTenths = Int((self * 10).rounded())
        let minutes = totalTenths / 600
        let seconds = (totalTenths % 600) / 10
        let tenths = totalTenths % 10
        if minutes > 0 {
            return String(format: "%d:%02d.%d", minutes, seconds, tenths)
        }
        return String(format: String(localized: "%d.%d giây", bundle: .appLanguage), seconds, tenths)
    }
}
