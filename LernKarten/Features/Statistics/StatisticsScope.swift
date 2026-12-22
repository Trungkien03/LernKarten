import Foundation

/// What the Statistics screen summarizes.
enum StatisticsScope {
    case library
    case studySet(StudySet)

    var title: String {
        switch self {
        case .library: String(localized: "statistics.title", bundle: .appLanguage)
        case .studySet(let studySet): studySet.title
        }
    }
}

/// Length of the activity chart.
enum StatisticsRange: Int, CaseIterable, Identifiable {
    case week = 7
    case month = 30

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .week: String(localized: "statistics.range.week", bundle: .appLanguage)
        case .month: String(localized: "statistics.range.month", bundle: .appLanguage)
        }
    }
}

/// Which figure the activity chart plots.
enum ActivityMetric: String, CaseIterable, Identifiable {
    case answers
    case studyTime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .answers: String(localized: "statistics.metric.answers", bundle: .appLanguage)
        case .studyTime: String(localized: "statistics.time", bundle: .appLanguage)
        }
    }
}
