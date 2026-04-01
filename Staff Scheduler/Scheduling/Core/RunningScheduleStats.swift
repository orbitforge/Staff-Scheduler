import Foundation

struct RunningScheduleStats: Equatable, Sendable {
    private(set) var totalShiftsByStaffID: [String: Int] = [:]
    private(set) var weeklyShiftsByStaffID: [String: [Int: Int]] = [:]
    private(set) var saturdayShiftsByStaffID: [String: Int] = [:]
    private(set) var assignedStaffIDsByDate: [Date: Set<String>] = [:]
    private(set) var assignedDatesByStaffID: [String: Set<Date>] = [:]

    func totalShifts(for staffID: String) -> Int {
        totalShiftsByStaffID[staffID, default: 0]
    }

    func shifts(for staffID: String, weekIndex: Int) -> Int {
        weeklyShiftsByStaffID[staffID]?[weekIndex, default: 0] ?? 0
    }

    func saturdayShifts(for staffID: String) -> Int {
        saturdayShiftsByStaffID[staffID, default: 0]
    }

    func assignedStaffIDs(on date: Date) -> Set<String> {
        assignedStaffIDsByDate[DateMath.startOfDay(date), default: []]
    }

    func hasAssignment(staffID: String, on date: Date) -> Bool {
        assignedStaffIDs(on: date).contains(staffID)
    }

    func consecutiveAssignedDaysEndingBefore(staffID: String, date: Date) -> Int {
        guard let assignedDates = assignedDatesByStaffID[staffID], !assignedDates.isEmpty else {
            return 0
        }

        var streakLength = 0
        var cursor = DateMath.addDays(-1, to: date)

        while assignedDates.contains(cursor) {
            streakLength += 1
            cursor = DateMath.addDays(-1, to: cursor)
        }

        return streakLength
    }

    mutating func recordAssignment(
        staffID: String,
        date: Date,
        weekday: Weekday,
        weekIndex: Int
    ) {
        let normalizedDate = DateMath.startOfDay(date)

        totalShiftsByStaffID[staffID, default: 0] += 1
        weeklyShiftsByStaffID[staffID, default: [:]][weekIndex, default: 0] += 1
        assignedStaffIDsByDate[normalizedDate, default: []].insert(staffID)
        assignedDatesByStaffID[staffID, default: []].insert(normalizedDate)

        if weekday == .saturday {
            saturdayShiftsByStaffID[staffID, default: 0] += 1
        }
    }
}
