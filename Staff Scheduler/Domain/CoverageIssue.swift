import Foundation

struct CoverageIssue: Codable, Equatable, Sendable {
    var date: Date
    var role: Role
    var requiredCount: Int
    var availableCount: Int
    var unavailableStaffNames: [String]
    var blockedStaffNames: [String]

    init(
        date: Date,
        role: Role,
        requiredCount: Int,
        availableCount: Int,
        unavailableStaffNames: [String] = [],
        blockedStaffNames: [String] = []
    ) {
        self.date = DateMath.startOfDay(date)
        self.role = role
        self.requiredCount = requiredCount
        self.availableCount = availableCount
        self.unavailableStaffNames = unavailableStaffNames
        self.blockedStaffNames = blockedStaffNames
    }

    private enum CodingKeys: String, CodingKey {
        case date
        case role
        case requiredCount
        case availableCount
        case unavailableStaffNames
        case blockedStaffNames
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        date = try DateMath.parseISODate(container.decode(String.self, forKey: .date))
        role = try container.decode(Role.self, forKey: .role)
        requiredCount = try container.decode(Int.self, forKey: .requiredCount)
        availableCount = try container.decode(Int.self, forKey: .availableCount)
        unavailableStaffNames = try container.decodeIfPresent([String].self, forKey: .unavailableStaffNames) ?? []
        blockedStaffNames = try container.decodeIfPresent([String].self, forKey: .blockedStaffNames) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(DateMath.formatISODate(date), forKey: .date)
        try container.encode(role, forKey: .role)
        try container.encode(requiredCount, forKey: .requiredCount)
        try container.encode(availableCount, forKey: .availableCount)
        try container.encode(unavailableStaffNames, forKey: .unavailableStaffNames)
        try container.encode(blockedStaffNames, forKey: .blockedStaffNames)
    }
}
