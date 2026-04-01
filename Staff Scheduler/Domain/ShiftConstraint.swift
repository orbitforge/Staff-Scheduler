import Foundation

struct ShiftConstraint: Codable, Equatable, Sendable {
    var role: Role
    var count: Int

    init(role: Role, count: Int) {
        self.role = role
        self.count = count
    }
}
