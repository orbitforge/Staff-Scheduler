#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct PCTFairnessDebugSummaryTests {
    private let builder = PCTFairnessDebugSummaryBuilder()

    @Test
    func summarizeReportsCompactDeterministicWeeklyPCTFairness() {
        let scheduleBlock = makeSmallGeneratedPCTScheduleFixture()
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "pct-a", name: "Ava PCT", role: .pct),
            SchedulingTestFixtures.makeStaff(
                id: "pct-b",
                name: "Bea PCT",
                role: .pct,
                preferences: StaffPreferences(preferThreeDays: true)
            ),
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
        ]

        let summary = builder.summarize(scheduleBlock: scheduleBlock, staffPool: staffPool)

        #expect(summary.debugDescription == """
        week 0 2026-04-05...2026-04-11
          total shifts: Ava PCT=4, Bea PCT=3
          openers: Ava PCT=2, Bea PCT=1
          closers: Ava PCT=1, Bea PCT=1
          close->open: Ava PCT 2026-04-06->2026-04-07
          repeats: Ava PCT Mon closer weeks[0,1], Ava PCT Tue opener weeks[0,1], Bea PCT Wed standard weeks[0,1]
          weekly cap: Ava PCT=4/4, Bea PCT=3/3
          unfilled priority: 2026-04-09 Thu opener#0
        week 1 2026-04-12...2026-04-18
          total shifts: Ava PCT=2, Bea PCT=1
          openers: Ava PCT=1, Bea PCT=0
          closers: Ava PCT=1, Bea PCT=0
          close->open: Ava PCT 2026-04-13->2026-04-14
          repeats: Ava PCT Mon closer weeks[0,1], Ava PCT Tue opener weeks[0,1], Bea PCT Wed standard weeks[0,1]
          weekly cap: none
          unfilled priority: none
        """)
    }

    @Test
    func summarizeExcludesRNAssignmentsAndIncludesUnscheduledPCTs() {
        let date = SchedulingTestFixtures.date("2026-04-05")
        let scheduleBlock = ScheduleBlock(
            startDate: date,
            weeks: 1,
            days: [
                DaySchedule(
                    date: date,
                    assignments: [
                        Assignment(role: .rn, position: 0, slotType: .opener, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "pct-a", name: "Ava PCT", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
        ]

        let summary = builder.summarize(scheduleBlock: scheduleBlock, staffPool: staffPool)

        #expect(summary.weeks.count == 1)
        #expect(summary.weeks[0].totalShiftsByPCT == [
            PCTFairnessDebugStaffCount(staffID: "pct-a", staffName: "Ava PCT", count: 0)
        ])
        #expect(summary.weeks[0].openerCountsByPCT[0].count == 0)
        #expect(summary.weeks[0].closerCountsByPCT[0].count == 0)
    }

    private func makeSmallGeneratedPCTScheduleFixture() -> ScheduleBlock {
        let startDate = SchedulingTestFixtures.date("2026-04-05")
        return ScheduleBlock(
            startDate: startDate,
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .pct, position: 0, slotType: .opener, staffId: "pct-b", staffName: "Bea PCT"),
                        Assignment(role: .rn, position: 0, slotType: .opener, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .pct, position: 0, slotType: .opener, staffId: "pct-a", staffName: "Ava PCT"),
                        Assignment(role: .pct, position: 1, slotType: .closer, staffId: "pct-a", staffName: "Ava PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-07"),
                    assignments: [
                        Assignment(role: .pct, position: 0, slotType: .opener, staffId: "pct-a", staffName: "Ava PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-08"),
                    assignments: [
                        Assignment(role: .pct, position: 1, slotType: .standard, staffId: "pct-b", staffName: "Bea PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-09"),
                    assignments: [
                        .unfilled(role: .pct, position: 0, slotType: .opener),
                        Assignment(role: .pct, position: 1, slotType: .closer, staffId: "pct-b", staffName: "Bea PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-10"),
                    assignments: [
                        Assignment(role: .pct, position: 2, slotType: .standard, staffId: "pct-a", staffName: "Ava PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-13"),
                    assignments: [
                        Assignment(role: .pct, position: 0, slotType: .closer, staffId: "pct-a", staffName: "Ava PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-14"),
                    assignments: [
                        Assignment(role: .pct, position: 0, slotType: .opener, staffId: "pct-a", staffName: "Ava PCT")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-15"),
                    assignments: [
                        Assignment(role: .pct, position: 1, slotType: .standard, staffId: "pct-b", staffName: "Bea PCT")
                    ]
                )
            ]
        )
    }
}
#endif
