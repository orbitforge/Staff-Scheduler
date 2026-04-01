#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct ScheduleBlockGenerationTests {
    private let generator = DayAssignmentGenerator()
    private let scheduleGenerator = ScheduleGenerator()

    @Test
    func generateScheduleBlockStartingAtDayCountPackagesContiguousDays() {
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .thursday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .friday, rnCount: 1, pctCount: 0)
        ]

        let block = generator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: 3,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ]
        )

        #expect(block.startDate == startDate)
        #expect(block.weeks == 1)
        #expect(block.days.count == 3)
        #expect(block.days.map(\.date) == [
            SchedulingTestFixtures.date("2026-04-01"),
            SchedulingTestFixtures.date("2026-04-02"),
            SchedulingTestFixtures.date("2026-04-03")
        ])
    }

    @Test
    func generateScheduleBlockStartingAtWeekCountBuildsFullWeekSpan() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 0)
        ]

        let block = generator.generateScheduleBlockStartingAt(
            startDate,
            weekCount: 2,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ]
        )

        #expect(block.startDate == startDate)
        #expect(block.weeks == 2)
        #expect(block.days.count == 14)
        #expect(block.days.first?.date == SchedulingTestFixtures.date("2026-03-29"))
        #expect(block.days.last?.date == SchedulingTestFixtures.date("2026-04-11"))
    }

    @Test
    func generateScheduleBlockStartingAtPreservesClosedAndUnfilledBehavior() {
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 0)
        ]

        let block = generator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: 2,
            dailyConstraints: constraints,
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ]
        )

        #expect(block.days.count == 2)
        #expect(block.days[0].isClosed == false)
        #expect(block.days[0].assignments.count == 2)
        #expect(block.days[0].assignments.filter(\.isUnfilled).count == 1)
        #expect(block.days[1].isClosed)
        #expect(block.days[1].assignments.isEmpty)
    }

    @Test
    func generateScheduleBlockStartingAtReturnsEmptyForNonPositiveCounts() {
        let startDate = SchedulingTestFixtures.date("2026-04-01")

        let dayCountBlock = generator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: 0,
            dailyConstraints: [],
            staffPool: []
        )

        let weekCountBlock = generator.generateScheduleBlockStartingAt(
            startDate,
            weekCount: -1,
            dailyConstraints: [],
            staffPool: []
        )

        #expect(dayCountBlock.weeks == 0)
        #expect(dayCountBlock.days.isEmpty)
        #expect(weekCountBlock.weeks == 0)
        #expect(weekCountBlock.days.isEmpty)
    }

    @Test
    func scheduleGeneratorDayCountMatchesDayAssignmentGeneratorOutput() {
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .thursday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .friday, rnCount: 1, pctCount: 0)
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn)
        ]

        let baseline = generator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: 3,
            dailyConstraints: constraints,
            staffPool: staffPool
        )
        let generated = scheduleGenerator.generateScheduleBlock(
            startingAt: startDate,
            dayCount: 3,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(generated == baseline)
    }

    @Test
    func scheduleGeneratorWeekCountMatchesDayAssignmentGeneratorOutput() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 0)
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn)
        ]

        let baseline = generator.generateScheduleBlockStartingAt(
            startDate,
            weekCount: 2,
            dailyConstraints: constraints,
            staffPool: staffPool
        )
        let generated = scheduleGenerator.generateScheduleBlock(
            startingAt: startDate,
            weekCount: 2,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(generated == baseline)
    }

    @Test
    func scheduleGeneratorIsDeterministicForIdenticalInputs() {
        let startDate = SchedulingTestFixtures.date("2026-04-01")
        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0),
            SchedulingTestFixtures.makeDayConstraint(weekday: .thursday, rnCount: 1, pctCount: 0)
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn)
        ]

        let first = scheduleGenerator.generateScheduleBlock(
            startingAt: startDate,
            dayCount: 5,
            dailyConstraints: constraints,
            staffPool: staffPool
        )
        let second = scheduleGenerator.generateScheduleBlock(
            startingAt: startDate,
            dayCount: 5,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(first == second)
    }
}
#endif
