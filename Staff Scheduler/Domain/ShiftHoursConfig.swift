import Foundation

struct ShiftHoursConfig: Codable, Equatable, Sendable {
    var role: Role
    var position: Int
    var hours: Double

    init(role: Role, position: Int, hours: Double) {
        self.role = role
        self.position = position
        self.hours = hours
    }
}
