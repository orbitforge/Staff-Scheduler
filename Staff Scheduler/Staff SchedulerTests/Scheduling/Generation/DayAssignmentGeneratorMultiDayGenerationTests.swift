#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct DayAssignmentGeneratorMultiDayGenerationTests {
    private let generator = DayAssignmentGenerator()
    private let scheduleStartDate = SchedulingTestFixtures.date("2026-03-29")

    @Test
    func generateDaySchedulesStartingAtReturnsContiguousOrderedDays() {
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: scheduleStartDate)
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .thursday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .friday, rnCount: 1, pctCount: 0)
        ]

        let schedules = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: 3,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            accumulator: &accumulator
        )

        #expect(schedules.count == 3)
        #expect(schedules.map(\.date) == [
            SchedulingTestFixtures.date("2026-04-01"),
            SchedulingTestFixtures.date("2026-04-02"),
            SchedulingTestFixtures.date("2026-04-03")
        ])
        #expect(schedules.map(\.dayOfWeek) == [.wednesday, .thursday, .friday])
    }

    @Test
    func generateDaySchedulesStartingAtCarriesAccumulatorAcrossDays() {
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: scheduleStartDate)
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .thursday, rnCount: 1, pctCount: 0)
        ]

        let schedules = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: 2,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn)
            ],
            accumulator: &accumulator
        )

        #expect(schedules.count == 2)
        #expect(schedules[0].assignments.map(\.staffId) == ["rn-a"])
        #expect(schedules[1].assignments.map(\.staffId) == ["rn-b"])
        #expect(accumulator.runningStats.totalShifts(for: "rn-a") == 1)
        #expect(accumulator.runningStats.totalShifts(for: "rn-b") == 1)
    }

    @Test
    func generateDaySchedulesStartingAtPreservesClosedDaysAndVisibleUnfilledAssignments() {
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: scheduleStartDate)
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 0)
        ]

        let schedules = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: 2,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            accumulator: &accumulator
        )

        #expect(schedules.count == 2)
        #expect(schedules[0].isClosed == false)
        #expect(schedules[0].assignments.count == 2)
        #expect(schedules[0].assignments.filter(\.isUnfilled).count == 1)
        #expect(schedules[1].isClosed)
        #expect(schedules[1].assignments.isEmpty)
    }

    @Test
    func generateDaySchedulesStartingAtReturnsEmptyForNonPositiveDayCount() {
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: scheduleStartDate)
        let startDate = SchedulingTestFixtures.date("2026-04-01")

        let zeroSchedules = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: 0,
            dailyConstraints: [],
            staffPool: [],
            accumulator: &accumulator
        )

        let negativeSchedules = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: -1,
            dailyConstraints: [],
            staffPool: [],
            accumulator: &accumulator
        )

        #expect(zeroSchedules.isEmpty)
        #expect(negativeSchedules.isEmpty)
    }
}
#endif
