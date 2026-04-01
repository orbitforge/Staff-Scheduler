import Foundation

struct DailyConstraint: Codable, Equatable, Sendable {
    var weekday: Weekday
    var shiftConstraints: [ShiftConstraint]

    init(weekday: Weekday, shiftConstraints: [ShiftConstraint]) {
        self.weekday = weekday
        self.shiftConstraints = shiftConstraints
    }

    func requirement(for role: Role) -> Int {
        shiftConstraints.first(where: { $0.role == role })?.count ?? 0
    }
}
