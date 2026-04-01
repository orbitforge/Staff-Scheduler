import Foundation

struct ScheduleBlock: Codable, Equatable, Sendable {
    var startDate: Date
    var weeks: Int
    var days: [DaySchedule]

    init(startDate: Date, weeks: Int, days: [DaySchedule]) {
        self.startDate = DateMath.startOfDay(startDate)
        self.weeks = weeks
        self.days = days
    }

    private enum CodingKeys: String, CodingKey {
        case startDate
        case weeks
        case days
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        startDate = try DateMath.parseISODate(container.decode(String.self, forKey: .startDate))
        weeks = try container.decode(Int.self, forKey: .weeks)
        days = try container.decodeIfPresent([DaySchedule].self, forKey: .days) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(DateMath.formatISODate(startDate), forKey: .startDate)
        try container.encode(weeks, forKey: .weeks)
        try container.encode(days, forKey: .days)
    }
}
