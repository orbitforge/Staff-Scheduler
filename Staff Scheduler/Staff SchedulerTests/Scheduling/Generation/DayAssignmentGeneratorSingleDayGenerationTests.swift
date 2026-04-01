#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct DayAssignmentGeneratorSingleDayGenerationTests {
    private let generator = DayAssignmentGenerator()
    private let date = SchedulingTestFixtures.date("2026-04-01")

    @Test
    func generateAssignmentsForDayFillsMultiplePositionsWithOneShiftPerDay() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let shifts = [
            SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            SchedulingTestFixtures.makeShift(role: .rn, position: 1)
        ]

        let assignments = generator.generateAssignmentsForDay(
            shifts: shifts,
            date: date,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1"),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2")
            ],
            accumulator: &accumulator
        )

        #expect(assignments.count == 2)
        #expect(assignments.map(\.position) == [0, 1])
        #expect(assignments.map(\.staffId) == ["rn-1", "rn-2"])
        #expect(accumulator.dayContext(for: date).assignedStaffIDs == ["rn-1", "rn-2"])
    }

    @Test
    func generateAssignmentsForDayLeavesLaterPositionUnfilledWhenNoEligibleStaffRemains() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let shifts = [
            SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            SchedulingTestFixtures.makeShift(role: .rn, position: 1)
        ]

        let assignments = generator.generateAssignmentsForDay(
            shifts: shifts,
            date: date,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1")
            ],
            accumulator: &accumulator
        )

        #expect(assignments.map(\.staffId) == ["rn-1", ScheduleConstants.unfilledStaffID])
        #expect(accumulator.runningStats.totalShifts(for: "rn-1") == 1)
    }

    @Test
    func generateAssignmentsForDayUsesDeterministicShiftOrderAndSlotPreference() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let shifts = [
            SchedulingTestFixtures.makeShift(role: .rn, position: 1, slotType: .closer),
            SchedulingTestFixtures.makeShift(role: .rn, position: 0, slotType: .opener)
        ]

        let assignments = generator.generateAssignmentsForDay(
            shifts: shifts,
            date: date,
            staffPool: [
                SchedulingTestFixtures.makeStaff(
                    id: "rn-close",
                    name: "Closer",
                    requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .close)]
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "rn-open",
                    name: "Opener",
                    requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .open)]
                )
            ],
            accumulator: &accumulator
        )

        #expect(assignments.map(\.position) == [0, 1])
        #expect(assignments.map(\.staffId) == ["rn-open", "rn-close"])
    }

    @Test
    func generateDayScheduleForDateBuildsRequiredAssignmentsFromDailyConstraintsAcrossRoles() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(
                weekday: .wednesday,
                rnCount: 2,
                pctCount: 1
            )
        ]

        let daySchedule = generator.generateDayScheduleForDate(
            date: date,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            accumulator: &accumulator
        )

        #expect(daySchedule.isClosed == false)
        #expect(daySchedule.assignments.count == 3)
        #expect(daySchedule.assignments.filter { $0.role == .rn }.count == 2)
        #expect(daySchedule.assignments.filter { $0.role == .pct }.count == 1)
    }

    @Test
    func generateDayScheduleForDateReturnsClosedDayWhenNoConstraintExistsForWeekday() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(
                weekday: .thursday,
                rnCount: 2,
                pctCount: 1
            )
        ]

        let daySchedule = generator.generateDayScheduleForDate(
            date: date,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1")
            ],
            accumulator: &accumulator
        )

        #expect(daySchedule.date == date)
        #expect(daySchedule.dayOfWeek == .wednesday)
        #expect(daySchedule.isClosed)
        #expect(daySchedule.assignments.isEmpty)
        #expect(accumulator.runningStats.totalShifts(for: "rn-1") == 0)
    }

    @Test
    func generateDayScheduleForDateLeavesUnfilledAssignmentsVisibleWhenStaffingIsInsufficient() {
        var accumulator = ScheduleStateAccumulator(
            scheduleStartDate: SchedulingTestFixtures.date("2026-03-29")
        )
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(
                weekday: .wednesday,
                rnCount: 2,
                pctCount: 1
            )
        ]

        let daySchedule = generator.generateDayScheduleForDate(
            date: date,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            accumulator: &accumulator
        )

        #expect(daySchedule.isClosed == false)
        #expect(daySchedule.assignments.count == 3)
        #expect(daySchedule.assignments.filter(\.isUnfilled).count == 2)
    }
}
#endif
