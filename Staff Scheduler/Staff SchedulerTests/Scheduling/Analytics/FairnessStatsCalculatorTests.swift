#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct FairnessStatsCalculatorTests {
    private let calculator = FairnessStatsCalculator()

    @Test
    func calculateBuildsPerStaffPerWeekTotalsAndSaturdayCounts() {
        let startDate = SchedulingTestFixtures.date("2026-03-29")
        let sunday = startDate
        let saturday = SchedulingTestFixtures.date("2026-04-04")
        let nextMonday = SchedulingTestFixtures.date("2026-04-06")

        let scheduleBlock = ScheduleBlock(
            startDate: startDate,
            weeks: 2,
            days: [
                DaySchedule(
                    date: sunday,
                    isClosed: false,
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: saturday,
                    isClosed: false,
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: nextMonday,
                    isClosed: false,
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2"),
                        .unfilled(role: .rn, position: 2)
                    ]
                )
            ]
        )

        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn)
        ]

        let report = calculator.calculate(scheduleBlock: scheduleBlock, staffPool: staffPool)

        #expect(report.weekCount == 2)
        #expect(report.totalFilledAssignments == 4)
        #expect(report.totalUnfilledAssignments == 1)
        #expect(report.staffReports.count == 3)

        let rn1 = report.staffReports.first(where: { $0.staffID == "rn-1" })
        let rn2 = report.staffReports.first(where: { $0.staffID == "rn-2" })
        let rn3 = report.staffReports.first(where: { $0.staffID == "rn-3" })

        #expect(rn1?.totalAssignments == 3)
        #expect(rn1?.saturdayAssignments == 1)
        #expect(rn1?.weeklyAssignments == [2, 1])

        #expect(rn2?.totalAssignments == 1)
        #expect(rn2?.saturdayAssignments == 0)
        #expect(rn2?.weeklyAssignments == [0, 1])

        #expect(rn3?.totalAssignments == 0)
        #expect(rn3?.saturdayAssignments == 0)
        #expect(rn3?.weeklyAssignments == [0, 0])
    }

    @Test
    func calculateIncludesAssignedStaffNotPresentInProvidedPool() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let scheduleBlock = ScheduleBlock(
            startDate: date,
            weeks: 1,
            days: [
                DaySchedule(
                    date: date,
                    isClosed: false,
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-external", staffName: "External PCT")
                    ]
                )
            ]
        )

        let report = calculator.calculate(scheduleBlock: scheduleBlock, staffPool: [])

        #expect(report.staffReports.count == 1)
        #expect(report.staffReports[0].staffID == "pct-external")
        #expect(report.staffReports[0].staffName == "External PCT")
        #expect(report.staffReports[0].role == .pct)
        #expect(report.staffReports[0].totalAssignments == 1)
        #expect(report.staffReports[0].weeklyAssignments == [1])
    }

    @Test
    func calculateAggregatesMixedRoleFilledAndUnfilledTotals() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let scheduleBlock = ScheduleBlock(
            startDate: date,
            weeks: 1,
            days: [
                DaySchedule(
                    date: date,
                    isClosed: false,
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1"),
                        .unfilled(role: .pct, position: 1)
                    ]
                )
            ]
        )

        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
        ]

        let report = calculator.calculate(scheduleBlock: scheduleBlock, staffPool: staffPool)

        #expect(report.totalFilledAssignments == 2)
        #expect(report.totalUnfilledAssignments == 1)
        #expect(report.staffReports.count == 3)
        #expect(report.staffReports.first(where: { $0.staffID == "pct-2" })?.totalAssignments == 0)
    }
}
#endif
