import Foundation

struct AssignmentPatternKey: Hashable, Sendable {
    let weekday: Weekday
    let role: Role
    let position: Int
    let slotType: ShiftSlotType
}

struct RunningScheduleStats: Equatable, Sendable {
    private(set) var totalShiftsByStaffID: [String: Int] = [:]
    private(set) var weeklyShiftsByStaffID: [String: [Int: Int]] = [:]
    private(set) var saturdayShiftsByStaffID: [String: Int] = [:]
    private(set) var fridayShiftsByStaffID: [String: Int] = [:]
    private(set) var weeklyOpenersByStaffID: [String: [Int: Int]] = [:]
    private(set) var weeklyClosersByStaffID: [String: [Int: Int]] = [:]
    private(set) var totalOpenersByStaffID: [String: Int] = [:]
    private(set) var totalClosersByStaffID: [String: Int] = [:]
    private(set) var assignedStaffIDsByDate: [Date: Set<String>] = [:]
    private(set) var assignedDatesByStaffID: [String: Set<Date>] = [:]
    private(set) var closerDatesByStaffID: [String: Set<Date>] = [:]
    private(set) var assignmentPatternCountsByStaffID: [String: [AssignmentPatternKey: Int]] = [:]

    func totalShifts(for staffID: String) -> Int {
        totalShiftsByStaffID[staffID, default: 0]
    }

    func shifts(for staffID: String, weekIndex: Int) -> Int {
        weeklyShiftsByStaffID[staffID]?[weekIndex, default: 0] ?? 0
    }

    func saturdayShifts(for staffID: String) -> Int {
        saturdayShiftsByStaffID[staffID, default: 0]
    }

    func fridayShifts(for staffID: String) -> Int {
        fridayShiftsByStaffID[staffID, default: 0]
    }

    func assignedStaffIDs(on date: Date) -> Set<String> {
        assignedStaffIDsByDate[DateMath.startOfDay(date), default: []]
    }

    func weeklyOpeners(for staffID: String, weekIndex: Int) -> Int {
        weeklyOpenersByStaffID[staffID]?[weekIndex, default: 0] ?? 0
    }

    func weeklyClosers(for staffID: String, weekIndex: Int) -> Int {
        weeklyClosersByStaffID[staffID]?[weekIndex, default: 0] ?? 0
    }

    func totalOpeners(for staffID: String) -> Int {
        totalOpenersByStaffID[staffID, default: 0]
    }

    func totalClosers(for staffID: String) -> Int {
        totalClosersByStaffID[staffID, default: 0]
    }

    func closedOnPreviousDay(staffID: String, date: Date) -> Bool {
        let previousDate = DateMath.addDays(-1, to: DateMath.startOfDay(date))
        return closerDatesByStaffID[staffID, default: []].contains(previousDate)
    }

    func repeatedPatternCount(
        for staffID: String,
        weekday: Weekday,
        role: Role,
        position: Int,
        slotType: ShiftSlotType
    ) -> Int {
        let key = AssignmentPatternKey(
            weekday: weekday,
            role: role,
            position: position,
            slotType: slotType
        )

        return assignmentPatternCountsByStaffID[staffID]?[key, default: 0] ?? 0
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
        weekIndex: Int,
        role: Role = .rn,
        position: Int = 0,
        slotType: ShiftSlotType = .standard
    ) {
        let normalizedDate = DateMath.startOfDay(date)

        totalShiftsByStaffID[staffID, default: 0] += 1
        weeklyShiftsByStaffID[staffID, default: [:]][weekIndex, default: 0] += 1
        assignedStaffIDsByDate[normalizedDate, default: []].insert(staffID)
        assignedDatesByStaffID[staffID, default: []].insert(normalizedDate)

        if weekday == .saturday {
            saturdayShiftsByStaffID[staffID, default: 0] += 1
        } else if weekday == .friday {
            fridayShiftsByStaffID[staffID, default: 0] += 1
        }

        switch slotType {
        case .opener:
            weeklyOpenersByStaffID[staffID, default: [:]][weekIndex, default: 0] += 1
            totalOpenersByStaffID[staffID, default: 0] += 1
        case .closer:
            weeklyClosersByStaffID[staffID, default: [:]][weekIndex, default: 0] += 1
            totalClosersByStaffID[staffID, default: 0] += 1
            closerDatesByStaffID[staffID, default: []].insert(normalizedDate)
        case .standard:
            break
        }

        let patternKey = AssignmentPatternKey(
            weekday: weekday,
            role: role,
            position: position,
            slotType: slotType
        )
        assignmentPatternCountsByStaffID[staffID, default: [:]][patternKey, default: 0] += 1
    }

    mutating func absorb(
        schedule: ScheduleBlock,
        excluding exclusions: Set<String> = [],
        weekStartsOn: Weekday = ScheduleConstants.weekStartsOn
    ) {
        let sortedDays = schedule.days.sorted { $0.date < $1.date }

        for (dayIndex, daySchedule) in sortedDays.enumerated() {
            let weekIndex = DateMath.weekIndex(
                for: daySchedule.date,
                relativeTo: schedule.startDate,
                weekStartsOn: weekStartsOn
            )

            for (assignmentIndex, assignment) in daySchedule.assignments.enumerated() {
                guard assignment.isUnfilled == false else {
                    continue
                }

                let exclusionKey = Self.exclusionKey(dayIndex: dayIndex, assignmentIndex: assignmentIndex)
                guard exclusions.contains(exclusionKey) == false else {
                    continue
                }

                recordAssignment(
                    staffID: assignment.staffId,
                    date: daySchedule.date,
                    weekday: daySchedule.dayOfWeek,
                    weekIndex: weekIndex,
                    role: assignment.role,
                    position: assignment.position,
                    slotType: assignment.slotType
                )
            }
        }
    }

    static func exclusionKey(dayIndex: Int, assignmentIndex: Int) -> String {
        "\(dayIndex)-\(assignmentIndex)"
    }
}
