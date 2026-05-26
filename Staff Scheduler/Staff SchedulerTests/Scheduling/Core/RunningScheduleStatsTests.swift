#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct RunningScheduleStatsTests {
    @Test
    func recordAssignmentAccumulatesTotalsWeekSaturdayAndFridayCounts() {
        var stats = RunningScheduleStats()

        let saturday = SchedulingTestFixtures.date("2026-04-04")
        let friday = SchedulingTestFixtures.date("2026-04-03")
        let monday = SchedulingTestFixtures.date("2026-04-06")

        stats.recordAssignment(staffID: "rn-1", date: saturday, weekday: .saturday, weekIndex: 0)
        stats.recordAssignment(staffID: "rn-1", date: friday, weekday: .friday, weekIndex: 0)
        stats.recordAssignment(staffID: "rn-1", date: monday, weekday: .monday, weekIndex: 1)

        #expect(stats.totalShifts(for: "rn-1") == 3)
        #expect(stats.shifts(for: "rn-1", weekIndex: 0) == 2)
        #expect(stats.shifts(for: "rn-1", weekIndex: 1) == 1)
        #expect(stats.saturdayShifts(for: "rn-1") == 1)
        #expect(stats.fridayShifts(for: "rn-1") == 1)
        #expect(stats.assignedStaffIDs(on: saturday) == ["rn-1"])
        #expect(stats.hasAssignment(staffID: "rn-1", on: monday))
    }

    @Test
    func consecutiveAssignedDaysEndingBeforeCountsOnlyContiguousPriorDays() {
        var stats = RunningScheduleStats()
        let march29 = SchedulingTestFixtures.date("2026-03-29")
        let march30 = SchedulingTestFixtures.date("2026-03-30")
        let march31 = SchedulingTestFixtures.date("2026-03-31")
        let april1 = SchedulingTestFixtures.date("2026-04-01")

        stats.recordAssignment(staffID: "rn-1", date: march29, weekday: .sunday, weekIndex: 0)
        stats.recordAssignment(staffID: "rn-1", date: march30, weekday: .monday, weekIndex: 0)
        stats.recordAssignment(staffID: "rn-1", date: march31, weekday: .tuesday, weekIndex: 0)

        #expect(stats.consecutiveAssignedDaysEndingBefore(staffID: "rn-1", date: april1) == 3)
        #expect(stats.consecutiveAssignedDaysEndingBefore(staffID: "rn-1", date: march31) == 2)
    }

    @Test
    func recordAssignmentTracksOpenersClosersAndCloseOnPreviousDay() {
        var stats = RunningScheduleStats()
        let tuesday = SchedulingTestFixtures.date("2026-03-31")
        let wednesday = SchedulingTestFixtures.date("2026-04-01")

        stats.recordAssignment(
            staffID: "pct-1",
            date: tuesday,
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
        )
        stats.recordAssignment(
            staffID: "pct-1",
            date: wednesday,
            weekday: .wednesday,
            weekIndex: 0,
            role: .pct,
            position: 0,
            slotType: .opener
        )

        #expect(stats.weeklyClosers(for: "pct-1", weekIndex: 0) == 1)
        #expect(stats.weeklyOpeners(for: "pct-1", weekIndex: 0) == 1)
        #expect(stats.totalClosers(for: "pct-1") == 1)
        #expect(stats.totalOpeners(for: "pct-1") == 1)
        #expect(stats.closedOnPreviousDay(staffID: "pct-1", date: wednesday))
        #expect(
            stats.repeatedPatternCount(
                for: "pct-1",
                weekday: .wednesday,
                role: .pct,
                position: 0,
                slotType: .opener
            ) == 1
        )
    }
}
#endif
