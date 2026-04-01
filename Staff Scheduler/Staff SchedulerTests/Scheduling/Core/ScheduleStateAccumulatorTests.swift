#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct ScheduleStateAccumulatorTests {
    @Test
    func dayContextUsesRecordedAssignmentsForSameDayEligibility() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let date = SchedulingTestFixtures.date("2026-04-06")
        let staff = SchedulingTestFixtures.makeStaff(id: "rn-1", role: .rn)
        let assignment = Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")

        accumulator.recordAssignment(assignment, on: date)
        let context = accumulator.dayContext(for: date)

        #expect(context.weekday == .monday)
        #expect(context.assignedStaffIDs == ["rn-1"])

        let generator = DayAssignmentGenerator()
        let result = generator.evaluateCandidate(
            staff: staff,
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 1),
            dayContext: context
        )

        #expect(result.isEligible == false)
        #expect(result.rejectionReasons == [.alreadyAssignedSameDay])
    }

    @Test
    func unfilledAssignmentsDoNotChangeRunningState() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let date = SchedulingTestFixtures.date("2026-04-02")

        accumulator.recordAssignment(.unfilled(role: .rn, position: 0), on: date)

        let context = accumulator.dayContext(for: date)
        #expect(context.assignedStaffIDs.isEmpty)
        #expect(accumulator.runningStats.totalShifts(for: "rn-1") == 0)
    }

    @Test
    func weekIndexIsDerivedFromScheduleStartDate() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )

        accumulator.recordAssignment(
            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
            on: SchedulingTestFixtures.date("2026-04-04")
        )
        accumulator.recordAssignment(
            Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1"),
            on: SchedulingTestFixtures.date("2026-04-05")
        )

        #expect(accumulator.runningStats.shifts(for: "rn-1", weekIndex: 0) == 1)
        #expect(accumulator.runningStats.shifts(for: "rn-1", weekIndex: 1) == 1)
    }
}
#endif
