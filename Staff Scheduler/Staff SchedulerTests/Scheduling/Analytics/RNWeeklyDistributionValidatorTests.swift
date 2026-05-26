#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct RNWeeklyDistributionValidatorTests {
    private let validator = RNWeeklyDistributionValidator()

    @Test
    func requestedRnAssignmentsCountTowardWeeklyDistribution() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 1,
            days: [
                DaySchedule(date: SchedulingTestFixtures.date("2026-03-29"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-03-30"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-03-31"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-01"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-02"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-b", staffName: "RN B")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-03"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-b", staffName: "RN B")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-04"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-c", staffName: "RN C")])
            ]
        )
        let staffPool = [
            SchedulingTestFixtures.makeStaff(
                id: "rn-a",
                name: "RN A",
                role: .rn,
                requestedDaysOn: [RequestedDayOn(date: SchedulingTestFixtures.date("2026-04-01"), shiftPreference: .any)]
            ),
            SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-c", name: "RN C", role: .rn)
        ]

        let report = validator.validate(schedule: schedule, staffPool: staffPool)

        #expect(report.isAcceptable == false)
        #expect(report.invalidWeekIndices == [0])
    }

    @Test
    func lockedRnAssignmentsDoNotInvalidateWeeklyDistribution() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 1,
            days: [
                DaySchedule(date: SchedulingTestFixtures.date("2026-03-29"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A", isLocked: true)]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-03-30"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-03-31"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-01"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN A")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-02"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-b", staffName: "RN B")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-03"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-b", staffName: "RN B")]),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-04"), assignments: [Assignment(role: .rn, position: 0, staffId: "rn-c", staffName: "RN C")])
            ]
        )
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-c", name: "RN C", role: .rn)
        ]

        let report = validator.validate(schedule: schedule, staffPool: staffPool)

        #expect(report.isAcceptable)
    }
}
#endif
