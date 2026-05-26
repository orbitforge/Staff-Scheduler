import Foundation

struct Assignment: Codable, Equatable, Sendable, Identifiable {
    var id: String {
        "\(role.rawValue)-\(position)-\(staffId)"
    }

    var role: Role
    var position: Int
    var slotType: ShiftSlotType
    var staffId: String
    var staffName: String
    var hours: Double?
    var isLocked: Bool
    var isAlert: Bool
    var alertMessage: String?

    init(
        role: Role,
        position: Int,
        slotType: ShiftSlotType = .standard,
        staffId: String,
        staffName: String,
        hours: Double? = nil,
        isLocked: Bool = false,
        isAlert: Bool = false,
        alertMessage: String? = nil
    ) {
        self.role = role
        self.position = position
        self.slotType = slotType
        self.staffId = staffId
        self.staffName = staffName
        self.hours = hours
        self.isLocked = isLocked
        self.isAlert = isAlert
        self.alertMessage = alertMessage
    }

    var isUnfilled: Bool {
        staffId == ScheduleConstants.unfilledStaffID
    }

    private enum CodingKeys: String, CodingKey {
        case role
        case position
        case slotType
        case staffId
        case staffName
        case hours
        case isLocked
        case isAlert
        case alertMessage
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        role = try container.decode(Role.self, forKey: .role)
        position = try container.decode(Int.self, forKey: .position)
        slotType = try container.decodeIfPresent(ShiftSlotType.self, forKey: .slotType) ?? .standard
        staffId = try container.decode(String.self, forKey: .staffId)
        staffName = try container.decode(String.self, forKey: .staffName)
        hours = try container.decodeIfPresent(Double.self, forKey: .hours)
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        isAlert = try container.decodeIfPresent(Bool.self, forKey: .isAlert) ?? false
        alertMessage = try container.decodeIfPresent(String.self, forKey: .alertMessage)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(role, forKey: .role)
        try container.encode(position, forKey: .position)
        try container.encode(slotType, forKey: .slotType)
        try container.encode(staffId, forKey: .staffId)
        try container.encode(staffName, forKey: .staffName)
        try container.encodeIfPresent(hours, forKey: .hours)
        try container.encode(isLocked, forKey: .isLocked)
        try container.encode(isAlert, forKey: .isAlert)
        try container.encodeIfPresent(alertMessage, forKey: .alertMessage)
    }

    static func unfilled(
        role: Role,
        position: Int,
        slotType: ShiftSlotType = .standard,
        hours: Double? = nil,
        isLocked: Bool = false
    ) -> Assignment {
        Assignment(
            role: role,
            position: position,
            slotType: slotType,
            staffId: ScheduleConstants.unfilledStaffID,
            staffName: ScheduleConstants.unfilledLabel,
            hours: hours,
            isLocked: isLocked,
            isAlert: false,
            alertMessage: nil
        )
    }
}
