import Foundation

struct DaySchedule: Codable, Equatable, Sendable {
    var date: Date
    var dayOfWeek: Weekday
    var isClosed: Bool
    var assignments: [Assignment]

    init(
        date: Date,
        dayOfWeek: Weekday? = nil,
        isClosed: Bool = false,
        assignments: [Assignment] = []
    ) {
        let normalizedDate = DateMath.startOfDay(date)
        self.date = normalizedDate
        self.dayOfWeek = dayOfWeek ?? DateMath.jsWeekday(for: normalizedDate)
        self.isClosed = isClosed
        self.assignments = assignments
    }

    private enum CodingKeys: String, CodingKey {
        case date
        case dayOfWeek
        case isClosed
        case assignments
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        date = try DateMath.parseISODate(container.decode(String.self, forKey: .date))
        dayOfWeek = try container.decodeIfPresent(Weekday.self, forKey: .dayOfWeek) ?? DateMath.jsWeekday(for: date)
        isClosed = try container.decodeIfPresent(Bool.self, forKey: .isClosed) ?? false
        assignments = try container.decodeIfPresent([Assignment].self, forKey: .assignments) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(DateMath.formatISODate(date), forKey: .date)
        try container.encode(dayOfWeek, forKey: .dayOfWeek)
        try container.encode(isClosed, forKey: .isClosed)
        try container.encode(assignments, forKey: .assignments)
    }
}
