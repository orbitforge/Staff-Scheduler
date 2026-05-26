import Foundation

struct StaffPreferences: Codable, Equatable, Sendable {
    var preferThreeDays: Bool
    var wantExtraShifts: Bool
    var preferFourDaysInARow: Bool
    var maxTwoConsecutive: Bool
    var maximizeSaturdays: Bool

    init(
        preferThreeDays: Bool = false,
        wantExtraShifts: Bool = false,
        preferFourDaysInARow: Bool = false,
        maxTwoConsecutive: Bool = false,
        maximizeSaturdays: Bool = false
    ) {
        self.preferThreeDays = preferThreeDays
        self.wantExtraShifts = wantExtraShifts
        self.preferFourDaysInARow = preferFourDaysInARow
        self.maxTwoConsecutive = maxTwoConsecutive
        self.maximizeSaturdays = maximizeSaturdays
    }

    func weeklyTarget(for role: Role) -> Int {
        switch role {
        case .rn:
            return 3
        case .pct:
            return preferThreeDays ? 3 : 4
        }
    }

    func weeklyHardCap(for role: Role) -> Int? {
        switch role {
        case .rn:
            return 3
        case .pct:
            return weeklyTarget(for: role)
        }
    }
}
