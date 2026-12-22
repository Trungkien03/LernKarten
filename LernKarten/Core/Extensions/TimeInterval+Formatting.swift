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
        return String(format: String(localized: "duration.stopwatchSeconds", bundle: .appLanguage), seconds, tenths)
    }
}

extension TimeInterval {
    /// Formats study time as `1 giờ 5 phút` / `1h 5m` in the app language; under a minute shows `0 phút`; hours only appear from 60 minutes.
    var studyDurationText: String {
        let roundedSeconds = (self / 60).rounded(.down) * 60
        let units: Set<Duration.UnitsFormatStyle.Unit> = roundedSeconds >= 3_600 ? [.hours, .minutes] : [.minutes]
        return Duration.seconds(roundedSeconds).formatted(
            .units(allowed: units, width: .abbreviated, zeroValueUnits: roundedSeconds == 0 ? .show(length: 1) : .hide)
                .locale(.appLanguage)
        )
    }
}
