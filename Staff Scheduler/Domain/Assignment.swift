import Foundation

struct Assignment: Codable, Equatable, Sendable, Identifiable {
    var id: String {
        "\(role.rawValue)-\(position)-\(staffId)"
    }

    var role: Role
    var position: Int
    var staffId: String
    var staffName: String
    var hours: Double?
    var isLocked: Bool
    var isAlert: Bool
    var alertMessage: String?

    init(
        role: Role,
        position: Int,
        staffId: String,
        staffName: String,
        hours: Double? = nil,
        isLocked: Bool = false,
        isAlert: Bool = false,
        alertMessage: String? = nil
    ) {
        self.role = role
        self.position = position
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

    static func unfilled(role: Role, position: Int, hours: Double? = nil, isLocked: Bool = false) -> Assignment {
        Assignment(
            role: role,
            position: position,
            staffId: ScheduleConstants.unfilledStaffID,
            staffName: ScheduleConstants.unfilledLabel,
            hours: hours,
            isLocked: isLocked,
            isAlert: false,
            alertMessage: nil
        )
    }
}
