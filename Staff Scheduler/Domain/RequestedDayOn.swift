import Foundation

enum RequestedShiftPreference: String, CaseIterable, Codable, Equatable, Sendable {
    case any
    case open
    case close
}

struct RequestedDayOn: Codable, Equatable, Sendable {
    var date: Date
    var shiftPreference: RequestedShiftPreference

    init(date: Date, shiftPreference: RequestedShiftPreference = .any) {
        self.date = DateMath.startOfDay(date)
        self.shiftPreference = shiftPreference
    }

    private enum CodingKeys: String, CodingKey {
        case date
        case shiftPreference
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let encodedDate = try container.decode(String.self, forKey: .date)
        date = try DateMath.parseISODate(encodedDate)
        shiftPreference = try container.decodeIfPresent(RequestedShiftPreference.self, forKey: .shiftPreference) ?? .any
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(DateMath.formatISODate(date), forKey: .date)
        try container.encode(shiftPreference, forKey: .shiftPreference)
    }
}
