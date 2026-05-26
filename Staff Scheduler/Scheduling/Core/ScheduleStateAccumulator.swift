import Foundation

struct ScheduleStateAccumulator {
    private let scheduleStartDate: Date
    private let weekStartsOn: Weekday

    private(set) var runningStats: RunningScheduleStats

    init(
        scheduleStartDate: Date,
        weekStartsOn: Weekday = ScheduleConstants.weekStartsOn,
        runningStats: RunningScheduleStats = RunningScheduleStats()
    ) {
        self.scheduleStartDate = DateMath.startOfDay(scheduleStartDate)
        self.weekStartsOn = weekStartsOn
        self.runningStats = runningStats
    }

    func dayContext(for date: Date) -> EligibilityDayContext {
        let normalizedDate = DateMath.startOfDay(date)
        return EligibilityDayContext(
            date: normalizedDate,
            weekday: DateMath.jsWeekday(for: normalizedDate),
            assignedStaffIDs: runningStats.assignedStaffIDs(on: normalizedDate),
            weekIndex: DateMath.weekIndex(
                for: normalizedDate,
                relativeTo: scheduleStartDate,
                weekStartsOn: weekStartsOn
            ),
            runningStats: runningStats
        )
    }

    func scoringContext(for date: Date, tieBreakSeed: Int = 0) -> CandidateScoringContext {
        CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            weekStartsOn: weekStartsOn,
            tieBreakSeed: tieBreakSeed,
            runningStats: runningStats
        )
    }

    mutating func recordAssignment(_ assignment: Assignment, on date: Date) {
        guard !assignment.isUnfilled else {
            return
        }

        let normalizedDate = DateMath.startOfDay(date)
        let weekIndex = DateMath.weekIndex(
            for: normalizedDate,
            relativeTo: scheduleStartDate,
            weekStartsOn: weekStartsOn
        )

        runningStats.recordAssignment(
            staffID: assignment.staffId,
            date: normalizedDate,
            weekday: DateMath.jsWeekday(for: normalizedDate),
            weekIndex: weekIndex,
            role: assignment.role,
            position: assignment.position,
            slotType: assignment.slotType
        )
    }

    mutating func absorb(daySchedule: DaySchedule) {
        for assignment in daySchedule.assignments {
            recordAssignment(assignment, on: daySchedule.date)
        }
    }
}
