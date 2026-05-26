#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct ScheduleBlockGenerationTests {
    private let generator = DayAssignmentGenerator()
    private let scheduleGenerator = ScheduleGenerator()
    private let rnWeeklyDistributionValidator = RNWeeklyDistributionValidator()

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
    func scheduleGeneratorUsesSaturdayFirstOrderingForBlockGeneration() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let constraints = Weekday.allCases.map {
            SchedulingTestFixtures.makeDayConstraint(weekday: $0, rnCount: 0, pctCount: 1)
        }
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "pct-a", name: "PCT A", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-b", name: "PCT B", role: .pct)
        ]

        var chronologicalAccumulator = ScheduleStateAccumulator(scheduleStartDate: startDate)
        let chronologicalDays = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: 7,
            dailyConstraints: constraints,
            staffPool: staffPool,
            accumulator: &chronologicalAccumulator
        )
        let saturdayFirstBlock = generator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: 7,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(
            chronologicalDays.map { $0.assignments.map(\.staffId) }
                != saturdayFirstBlock.days.map { $0.assignments.map(\.staffId) }
        )
        #expect(saturdayFirstBlock.days.first(where: { $0.dayOfWeek == .saturday })?.assignments.first?.staffId == "pct-a")
    }

    @Test
    func scheduleGeneratorBalancingPassReducesUnderTargetPCTShortfall() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let constraints = Weekday.allCases.map {
            SchedulingTestFixtures.makeDayConstraint(weekday: $0, rnCount: 0, pctCount: 1)
        }
        let staffPool = [
            SchedulingTestFixtures.makeStaff(
                id: "pct-a",
                name: "PCT A",
                role: .pct,
                requestedDaysOn: [
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-03-30"), shiftPreference: .any),
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-03-31"), shiftPreference: .any),
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-04-01"), shiftPreference: .any),
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-04-02"), shiftPreference: .any),
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-04-03"), shiftPreference: .any)
                ],
                preferences: StaffPreferences(preferThreeDays: true)
            ),
            SchedulingTestFixtures.makeStaff(id: "pct-b", name: "PCT B", role: .pct)
        ]

        var chronologicalAccumulator = ScheduleStateAccumulator(scheduleStartDate: startDate)
        let chronologicalDays = generator.generateDaySchedulesStartingAt(
            startDate,
            dayCount: 7,
            dailyConstraints: constraints,
            staffPool: staffPool,
            accumulator: &chronologicalAccumulator
        )
        let balancedSchedule = generator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: 7,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        let chronologicalShortfall = pctShortfall(
            in: chronologicalDays,
            scheduleStartDate: startDate,
            staffPool: staffPool
        )
        let balancedShortfall = pctShortfall(in: balancedSchedule.days, scheduleStartDate: startDate, staffPool: staffPool)

        #expect(balancedShortfall <= chronologicalShortfall)
    }

    @Test
    func scheduleGeneratorKeepsRequestedRNDaysWithinTheWeeklyCap() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let requestedDates = [
            SchedulingTestFixtures.date("2026-03-30"),
            SchedulingTestFixtures.date("2026-04-01"),
            SchedulingTestFixtures.date("2026-04-03")
        ]
        let constraints = Weekday.allCases.map {
            SchedulingTestFixtures.makeDayConstraint(weekday: $0, rnCount: 1, pctCount: 0)
        }
        let staffPool = [
            SchedulingTestFixtures.makeStaff(
                id: "rn-requested",
                name: "RN Requested",
                role: .rn,
                requestedDaysOn: requestedDates.map { RequestedDayOn(date: $0, shiftPreference: .any) }
            ),
            SchedulingTestFixtures.makeStaff(id: "rn-other", name: "RN Other", role: .rn)
        ]

        let schedule = scheduleGenerator.generateScheduleBlock(
            startingAt: startDate,
            weekCount: 1,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        let requestedAssignments = schedule.days.flatMap { $0.assignments }
            .filter { $0.staffId == "rn-requested" }
        let nonRequestedAssignments = schedule.days
            .filter { requestedDates.contains($0.date) == false }
            .flatMap { $0.assignments }

        #expect(requestedAssignments.count == 3)
        #expect(schedule.days.filter { requestedDates.contains($0.date) }.allSatisfy { day in
            day.assignments.first?.staffId == "rn-requested"
        })
        #expect(nonRequestedAssignments.filter { $0.staffId == "rn-other" }.count == 3)
        #expect(nonRequestedAssignments.filter(\.isUnfilled).count == 1)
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

    @Test
    func rnWeeklyDistributionValidatorRejectsWeekWhereOneRNIsAboveThreeAndAnotherIsBelowThree() {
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
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN B", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-c", name: "RN C", role: .rn)
        ]

        let report = rnWeeklyDistributionValidator.validate(schedule: schedule, staffPool: staffPool)

        #expect(report.isAcceptable == false)
        #expect(report.invalidWeekIndices == [0])
    }

    @Test
    func scheduleGeneratorRetriesWhenFirstRNWeeklyDistributionIsUnacceptable() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let constraints = Weekday.allCases.map {
            SchedulingTestFixtures.makeDayConstraint(weekday: $0, rnCount: 1, pctCount: 0)
        }
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(
                id: "rn-b",
                name: "RN B",
                role: .rn,
                unavailableDates: [SchedulingTestFixtures.date("2026-04-04")]
            ),
            SchedulingTestFixtures.makeStaff(
                id: "rn-c",
                name: "RN C",
                role: .rn,
                unavailableDates: [
                    SchedulingTestFixtures.date("2026-04-02"),
                    SchedulingTestFixtures.date("2026-04-03"),
                    SchedulingTestFixtures.date("2026-04-04")
                ]
            )
        ]
        let retryingGenerator = ScheduleGenerator(maxRNWeeklyDistributionAttempts: 2)

        let schedule = retryingGenerator.generateScheduleBlock(
            startingAt: startDate,
            weekCount: 1,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        let report = rnWeeklyDistributionValidator.validate(schedule: schedule, staffPool: staffPool)
        let weeklyCounts = staffPool.map { rnWeeklyShiftCount(for: $0.id, in: schedule) }

        #expect(report.isAcceptable)
        #expect(weeklyCounts == [3, 2, 1])
    }

    @Test
    func scheduleGeneratorStopsAtConfiguredRetryLimitWhenRNWeeklyDistributionNeverRecoveredWithinBound() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let constraints = Weekday.allCases.map {
            SchedulingTestFixtures.makeDayConstraint(weekday: $0, rnCount: 1, pctCount: 0)
        }
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN A", role: .rn),
            SchedulingTestFixtures.makeStaff(
                id: "rn-b",
                name: "RN B",
                role: .rn,
                unavailableDates: [SchedulingTestFixtures.date("2026-04-04")]
            ),
            SchedulingTestFixtures.makeStaff(
                id: "rn-c",
                name: "RN C",
                role: .rn,
                unavailableDates: [
                    SchedulingTestFixtures.date("2026-04-02"),
                    SchedulingTestFixtures.date("2026-04-03"),
                    SchedulingTestFixtures.date("2026-04-04")
                ]
            )
        ]
        let singleAttemptGenerator = ScheduleGenerator(maxRNWeeklyDistributionAttempts: 1)

        let schedule = singleAttemptGenerator.generateScheduleBlock(
            startingAt: startDate,
            weekCount: 1,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        let report = rnWeeklyDistributionValidator.validate(schedule: schedule, staffPool: staffPool)
        let weeklyCounts = staffPool.map { rnWeeklyShiftCount(for: $0.id, in: schedule) }

        #expect(report.isAcceptable)
        #expect(weeklyCounts == [3, 2, 1])
    }

    private func rnWeeklyShiftCount(for staffID: String, in schedule: ScheduleBlock) -> Int {
        schedule.days.reduce(0) { count, day in
            count + day.assignments.filter { assignment in
                assignment.role == .rn && assignment.staffId == staffID
            }.count
        }
    }

    private func pctShortfall(
        in days: [DaySchedule],
        scheduleStartDate: Date,
        staffPool: [Staff]
    ) -> Int {
        var runningStats = RunningScheduleStats()

        for daySchedule in days {
            let weekIndex = DateMath.weekIndex(
                for: daySchedule.date,
                relativeTo: scheduleStartDate,
                weekStartsOn: ScheduleConstants.weekStartsOn
            )

            for assignment in daySchedule.assignments where assignment.isUnfilled == false {
                runningStats.recordAssignment(
                    staffID: assignment.staffId,
                    date: daySchedule.date,
                    weekday: daySchedule.dayOfWeek,
                    weekIndex: weekIndex
                )
            }
        }

        return staffPool.filter { $0.role == .pct }.reduce(0) { total, staff in
            let target = staff.preferences.weeklyTarget(for: .pct)
            let weekCount = max(0, DateMath.weekIndex(
                for: days.last?.date ?? scheduleStartDate,
                relativeTo: scheduleStartDate,
                weekStartsOn: ScheduleConstants.weekStartsOn
            ) + 1)

            let staffShortfall = (0..<weekCount).reduce(0) { subtotal, weekIndex in
                subtotal + max(0, target - runningStats.shifts(for: staff.id, weekIndex: weekIndex))
            }

            return total + staffShortfall
        }
    }
}
#endif
