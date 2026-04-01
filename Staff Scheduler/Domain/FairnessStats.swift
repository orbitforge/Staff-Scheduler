import Foundation

struct WeeklyStats: Codable, Equatable, Sendable {
    var weekIndex: Int
    var shifts: Int
    var hours: Double
    var saturdays: Int

    init(weekIndex: Int, shifts: Int, hours: Double, saturdays: Int) {
        self.weekIndex = weekIndex
        self.shifts = shifts
        self.hours = hours
        self.saturdays = saturdays
    }
}

struct FairnessStats: Codable, Equatable, Sendable {
    var staffId: String
    var totalShifts: Int
    var totalHours: Double
    var saturdays: Int
    var pct1Count: Int
    var pct6Count: Int
    var weeklyStats: [WeeklyStats]

    init(
        staffId: String,
        totalShifts: Int,
        totalHours: Double,
        saturdays: Int,
        pct1Count: Int,
        pct6Count: Int,
        weeklyStats: [WeeklyStats]
    ) {
        self.staffId = staffId
        self.totalShifts = totalShifts
        self.totalHours = totalHours
        self.saturdays = saturdays
        self.pct1Count = pct1Count
        self.pct6Count = pct6Count
        self.weeklyStats = weeklyStats
    }
}
