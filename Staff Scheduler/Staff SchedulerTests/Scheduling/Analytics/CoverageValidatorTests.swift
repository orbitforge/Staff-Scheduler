#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct CoverageValidatorTests {
    private let validator = CoverageValidator()

    @Test
    func validateReportsAssignmentGapWhenStaffAvailabilityCouldCoverMissingSlot() {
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
                        .unfilled(role: .rn, position: 1)
                    ]
                )
            ]
        )

        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 0)
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn)
        ]

        let report = validator.validate(
            scheduleBlock: scheduleBlock,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(report.totalRequiredSlots == 2)
        #expect(report.totalFilledSlots == 1)
        #expect(report.totalUnfilledSlots == 1)
        #expect(report.totalAvailabilityLimitedShortage == 0)
        #expect(report.totalAssignmentGap == 1)

        let roleReport = report.dayReports[0].roleReports[0]
        #expect(roleReport.role == .rn)
        #expect(roleReport.availableStaffCount == 2)
        #expect(roleReport.availabilityLimitedShortage == 0)
        #expect(roleReport.assignmentGap == 1)
    }

    @Test
    func validateAttributesShortageToAvailabilityWhenInsufficientEligibleStaff() {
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
                        .unfilled(role: .rn, position: 1)
                    ]
                )
            ]
        )

        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 0)
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
            SchedulingTestFixtures.makeStaff(
                id: "rn-2",
                name: "RN 2",
                role: .rn,
                blockedDays: [.wednesday]
            )
        ]

        let report = validator.validate(
            scheduleBlock: scheduleBlock,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(report.totalRequiredSlots == 2)
        #expect(report.totalFilledSlots == 1)
        #expect(report.totalUnfilledSlots == 1)
        #expect(report.totalAvailabilityLimitedShortage == 1)
        #expect(report.totalAssignmentGap == 0)

        let roleReport = report.dayReports[0].roleReports[0]
        #expect(roleReport.availableStaffCount == 1)
        #expect(roleReport.availabilityLimitedShortage == 1)
        #expect(roleReport.assignmentGap == 0)
    }

    @Test
    func validateLeavesClosedOrUnconstrainedDaysAtZeroRequirements() {
        let date = SchedulingTestFixtures.date("2026-04-02")
        let scheduleBlock = ScheduleBlock(
            startDate: date,
            weeks: 1,
            days: [
                DaySchedule(
                    date: date,
                    isClosed: true,
                    assignments: []
                )
            ]
        )

        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0)
        ]

        let report = validator.validate(
            scheduleBlock: scheduleBlock,
            dailyConstraints: constraints,
            staffPool: []
        )

        #expect(report.totalRequiredSlots == 0)
        #expect(report.totalFilledSlots == 0)
        #expect(report.totalUnfilledSlots == 0)
        #expect(report.dayReports[0].roleReports.isEmpty)
    }

    @Test
    func validateAggregatesRequirementsAcrossMultipleRoles() {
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

        let constraints = [
            SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 2)
        ]
        let staffPool = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
        ]

        let report = validator.validate(
            scheduleBlock: scheduleBlock,
            dailyConstraints: constraints,
            staffPool: staffPool
        )

        #expect(report.totalRequiredSlots == 3)
        #expect(report.totalFilledSlots == 2)
        #expect(report.totalUnfilledSlots == 1)
        #expect(report.totalAvailabilityLimitedShortage == 0)
        #expect(report.totalAssignmentGap == 1)
        #expect(report.dayReports[0].roleReports.count == 2)
    }
}
#endif
