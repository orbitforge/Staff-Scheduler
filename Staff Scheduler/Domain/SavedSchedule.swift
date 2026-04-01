import Foundation

struct SavedSchedule: Codable, Equatable, Sendable {
    var schedule: ScheduleBlock
    var savedAt: Date

    init(schedule: ScheduleBlock, savedAt: Date = Date()) {
        self.schedule = schedule
        self.savedAt = DateMath.startOfDay(savedAt)
    }

    private enum CodingKeys: String, CodingKey {
        case schedule
        case savedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schedule = try container.decode(ScheduleBlock.self, forKey: .schedule)
        savedAt = try DateMath.parseISODate(container.decode(String.self, forKey: .savedAt))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schedule, forKey: .schedule)
        try container.encode(DateMath.formatISODate(savedAt), forKey: .savedAt)
    }
}
