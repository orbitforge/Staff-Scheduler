import Foundation

struct GlobalSettings: Codable, Equatable, Sendable {
    var startDate: Date
    var weeks: Int
    var dailyConstraints: [DailyConstraint]
    var shiftHours: [ShiftHoursConfig]

    init(
        startDate: Date,
        weeks: Int = ScheduleConstants.defaultWeeks,
        dailyConstraints: [DailyConstraint] = [],
        shiftHours: [ShiftHoursConfig] = []
    ) {
        self.startDate = DateMath.startOfDay(startDate)
        self.weeks = weeks
        self.dailyConstraints = dailyConstraints
        self.shiftHours = shiftHours
    }

    private enum CodingKeys: String, CodingKey {
        case startDate
        case weeks
        case dailyConstraints
        case shiftHours
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        startDate = try DateMath.parseISODate(container.decode(String.self, forKey: .startDate))
        weeks = try container.decodeIfPresent(Int.self, forKey: .weeks) ?? ScheduleConstants.defaultWeeks
        dailyConstraints = try container.decodeIfPresent([DailyConstraint].self, forKey: .dailyConstraints) ?? []
        shiftHours = try container.decodeIfPresent([ShiftHoursConfig].self, forKey: .shiftHours) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(DateMath.formatISODate(startDate), forKey: .startDate)
        try container.encode(weeks, forKey: .weeks)
        try container.encode(dailyConstraints, forKey: .dailyConstraints)
        try container.encode(shiftHours, forKey: .shiftHours)
    }
}
