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

    @Test
    func regenerateWeekSchedulePreservesLockedAssignmentsAndCarriesStatsAcrossTargetedWeek() throws {
        let schedule = ScheduleBlock(
            startDate: scheduleStartDate,
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-29"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )

        let regeneratedWeek = try #require(
            generator.regenerateWeekSchedule(
                in: schedule,
                weekIndex: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 0),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 0)
                ],
                staffPool: [
                    SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                    SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                    SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn)
                ]
            )
        )

        #expect(regeneratedWeek == [
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-05"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                    Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
                ]
            ),
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-06"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                ]
            )
        ])
    }

    @Test
    func regenerateScheduleBlockPreservesLockedAssignmentsAndRegeneratesUnlockedSlotsAcrossEntireSchedule() {
        let schedule = ScheduleBlock(
            startDate: scheduleStartDate,
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-29"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-30"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )

        let regeneratedSchedule = generator.regenerateScheduleBlock(
            in: schedule,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 0),
                SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 0)
            ],
            staffPool: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn)
            ]
        )

        #expect(regeneratedSchedule.startDate == schedule.startDate)
        #expect(regeneratedSchedule.weeks == schedule.weeks)
        #expect(regeneratedSchedule.days == [
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-03-29"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                    Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
                ]
            ),
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-03-30"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                ]
            ),
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-05"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2", isLocked: true),
                    Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1")
                ]
            )
        ])
    }

    @Test
    func generateScheduleBlockImprovesPctOpenerCloserDistributionAndAvoidsExactWeeklyClone() {
        let constraints: [DailyConstraint] = [
            .init(weekday: .sunday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)]),
            .init(weekday: .monday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)]),
            .init(weekday: .tuesday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)]),
            .init(weekday: .wednesday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)]),
            .init(weekday: .thursday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)]),
            .init(weekday: .friday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)]),
            .init(weekday: .saturday, shiftConstraints: [ShiftConstraint(role: .pct, count: 3)])
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "pct-a", name: "A", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-b", name: "B", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-c", name: "C", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-d", name: "D", role: .pct)
        ]

        let schedule = generator.generateScheduleBlockStartingAt(
            scheduleStartDate,
            weekCount: 2,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        let week0 = schedule.days.filter {
            DateMath.weekIndex(for: $0.date, relativeTo: scheduleStartDate, weekStartsOn: .sunday) == 0
        }
        let week1 = schedule.days.filter {
            DateMath.weekIndex(for: $0.date, relativeTo: scheduleStartDate, weekStartsOn: .sunday) == 1
        }

        func counts(in days: [DaySchedule], slotType: ShiftSlotType) -> [String: Int] {
            var result: [String: Int] = [:]
            for day in days {
                for assignment in day.assignments where assignment.role == .pct && assignment.slotType == slotType && !assignment.isUnfilled {
                    result[assignment.staffId, default: 0] += 1
                }
            }
            return result
        }

        let week0Openers = counts(in: week0, slotType: .opener)
        let week1Openers = counts(in: week1, slotType: .opener)
        let week0Closers = counts(in: week0, slotType: .closer)
        let week1Closers = counts(in: week1, slotType: .closer)

        for staff in staffPool {
            #expect((week0Openers[staff.id] ?? 0) >= 1)
            #expect((week1Openers[staff.id] ?? 0) >= 1)
            #expect((week0Closers[staff.id] ?? 0) <= 1)
            #expect((week1Closers[staff.id] ?? 0) <= 1)
        }

        let week0OpenerByWeekday = Dictionary(
            uniqueKeysWithValues: week0.compactMap { day -> (Weekday, String)? in
                guard let opener = day.assignments.first(where: { $0.role == .pct && $0.slotType == .opener && !$0.isUnfilled }) else {
                    return nil
                }
                return (day.dayOfWeek, opener.staffId)
            }
        )
        let week1OpenerByWeekday = Dictionary(
            uniqueKeysWithValues: week1.compactMap { day -> (Weekday, String)? in
                guard let opener = day.assignments.first(where: { $0.role == .pct && $0.slotType == .opener && !$0.isUnfilled }) else {
                    return nil
                }
                return (day.dayOfWeek, opener.staffId)
            }
        )

        let identicalWeekdayOpeners = week0OpenerByWeekday.filter { weekday, staffID in
            week1OpenerByWeekday[weekday] == staffID
        }.count

        #expect(identicalWeekdayOpeners < 7)
    }

    @Test
    func fourWeekScheduleDistributesPctOpenersAcrossEligibleStaff() {
        let staffPool = pctFairnessStaffPool()
        let schedule = generator.generateScheduleBlockStartingAt(
            scheduleStartDate,
            weekCount: 4,
            dailyConstraints: fullWeekPctConstraints(pctCount: 6),
            staffPool: staffPool
        )

        let summary = PCTFairnessDebugSummaryBuilder().summarize(
            scheduleBlock: schedule,
            staffPool: staffPool
        )
        let openerCounts = aggregateCounts(summary.weeks.flatMap(\.openerCountsByPCT))

        #expect(openerCounts.values.min() == 3)
        #expect(openerCounts.values.max() == 4)
    }

    @Test
    func fourWeekScheduleDistributesPctClosersAcrossEligibleStaff() {
        let staffPool = pctFairnessStaffPool()
        let schedule = generator.generateScheduleBlockStartingAt(
            scheduleStartDate,
            weekCount: 4,
            dailyConstraints: fullWeekPctConstraints(pctCount: 6),
            staffPool: staffPool
        )

        let summary = PCTFairnessDebugSummaryBuilder().summarize(
            scheduleBlock: schedule,
            staffPool: staffPool
        )
        let closerCounts = aggregateCounts(summary.weeks.flatMap(\.closerCountsByPCT))

        #expect(closerCounts.values.min() == 3)
        #expect(closerCounts.values.max() == 3)
    }

    @Test
    func constrainedPctReceivesSaturdayWhenNeededToReachWeeklyTarget() {
        let constrained = SchedulingTestFixtures.makeStaff(
            id: "pct-constrained",
            name: "Constrained",
            role: .pct,
            blockedDays: [.sunday, .tuesday, .thursday]
        )
        let flexible = SchedulingTestFixtures.makeStaff(
            id: "pct-flexible",
            name: "Flexible",
            role: .pct
        )

        let schedule = generator.generateScheduleBlockStartingAt(
            scheduleStartDate,
            weekCount: 1,
            dailyConstraints: [
                .init(weekday: .monday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)]),
                .init(weekday: .wednesday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)]),
                .init(weekday: .friday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)]),
                .init(weekday: .saturday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)])
            ],
            staffPool: [flexible, constrained]
        )

        let constrainedAssignments = schedule.days.flatMap(\.assignments).filter {
            $0.staffId == constrained.id
        }
        let saturday = schedule.days.first { $0.dayOfWeek == .saturday }

        #expect(constrainedAssignments.count == 4)
        #expect(saturday?.assignments.contains { $0.staffId == constrained.id } == true)
    }

    @Test
    func constrainedPctSaturdayTargetCompletionIsDeterministic() {
        let constrained = SchedulingTestFixtures.makeStaff(
            id: "pct-constrained",
            name: "Constrained",
            role: .pct,
            blockedDays: [.sunday, .tuesday, .thursday]
        )
        let flexible = SchedulingTestFixtures.makeStaff(
            id: "pct-flexible",
            name: "Flexible",
            role: .pct
        )
        let constraints = [
            DailyConstraint(weekday: .monday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)]),
            DailyConstraint(weekday: .wednesday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)]),
            DailyConstraint(weekday: .friday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)]),
            DailyConstraint(weekday: .saturday, shiftConstraints: [ShiftConstraint(role: .pct, count: 2)])
        ]

        let firstSchedule = generator.generateScheduleBlockStartingAt(
            scheduleStartDate,
            weekCount: 1,
            dailyConstraints: constraints,
            staffPool: [flexible, constrained]
        )
        let secondSchedule = generator.generateScheduleBlockStartingAt(
            scheduleStartDate,
            weekCount: 1,
            dailyConstraints: constraints,
            staffPool: [flexible, constrained]
        )

        #expect(firstSchedule == secondSchedule)
    }

    private func fullWeekPctConstraints(pctCount: Int) -> [DailyConstraint] {
        Weekday.allCases.map { weekday in
            DailyConstraint(
                weekday: weekday,
                shiftConstraints: [ShiftConstraint(role: .pct, count: pctCount)]
            )
        }
    }

    private func pctFairnessStaffPool() -> [Staff] {
        (1...8).map { index in
            SchedulingTestFixtures.makeStaff(
                id: "pct-\(index)",
                name: "PCT \(index)",
                role: .pct
            )
        }
    }

    private func aggregateCounts(_ counts: [PCTFairnessDebugStaffCount]) -> [String: Int] {
        counts.reduce(into: [:]) { result, count in
            result[count.staffID, default: 0] += count.count
        }
    }
}
#endif
