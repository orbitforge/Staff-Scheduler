#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct EligibilityFilterTests {
    private let filter = EligibilityFilter()

    @Test
    func roleMatchPassAndFail() {
        let shift = SchedulingTestFixtures.makeShift(role: .rn)
        let context = SchedulingTestFixtures.makeDayContext()
        let rnStaff = SchedulingTestFixtures.makeStaff(id: "rn-1", role: .rn)
        let pctStaff = SchedulingTestFixtures.makeStaff(id: "pct-1", role: .pct)

        let passResult = filter.evaluate(staff: rnStaff, shift: shift, dayContext: context)
        let failResult = filter.evaluate(staff: pctStaff, shift: shift, dayContext: context)

        #expect(passResult.isEligible)
        #expect(failResult.isEligible == false)
        #expect(failResult.rejectionReasons == [.roleMismatch])
    }

    @Test
    func qualificationPassAndFailForOpenerAndCloser() {
        let context = SchedulingTestFixtures.makeDayContext()
        let openerShift = SchedulingTestFixtures.makeShift(slotType: .opener)
        let closerShift = SchedulingTestFixtures.makeShift(slotType: .closer)
        let qualified = SchedulingTestFixtures.makeStaff(canOpen: true, canClose: true)
        let openOnly = SchedulingTestFixtures.makeStaff(id: "rn-2", canOpen: true, canClose: false)
        let closeOnly = SchedulingTestFixtures.makeStaff(id: "rn-3", canOpen: false, canClose: true)

        #expect(filter.evaluate(staff: qualified, shift: openerShift, dayContext: context).isEligible)
        #expect(filter.evaluate(staff: qualified, shift: closerShift, dayContext: context).isEligible)

        let openerFail = filter.evaluate(staff: closeOnly, shift: openerShift, dayContext: context)
        let closerFail = filter.evaluate(staff: openOnly, shift: closerShift, dayContext: context)

        #expect(openerFail.isEligible == false)
        #expect(openerFail.rejectionReasons == [.missingOpenerQualification])
        #expect(closerFail.isEligible == false)
        #expect(closerFail.rejectionReasons == [.missingCloserQualification])
    }

    @Test
    func oneShiftPerDayPassAndFail() {
        let shift = SchedulingTestFixtures.makeShift(role: .rn)
        let staff = SchedulingTestFixtures.makeStaff(id: "rn-9", role: .rn)
        let passContext = SchedulingTestFixtures.makeDayContext(assignedStaffIDs: [])
        let failContext = SchedulingTestFixtures.makeDayContext(assignedStaffIDs: ["rn-9"])

        let passResult = filter.evaluate(staff: staff, shift: shift, dayContext: passContext)
        let failResult = filter.evaluate(staff: staff, shift: shift, dayContext: failContext)

        #expect(passResult.isEligible)
        #expect(failResult.isEligible == false)
        #expect(failResult.rejectionReasons == [.alreadyAssignedSameDay])
    }

    @Test
    func pctWeeklyHardCapExcludesWhenAtLimitWithoutExtra() {
        var stats = RunningScheduleStats()
        for date in ["2026-03-29", "2026-03-30", "2026-03-31", "2026-04-01"] {
            stats.recordAssignment(
                staffID: "pct-1",
                date: SchedulingTestFixtures.date(date),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(date)),
                weekIndex: 0
            )
        }

        let result = filter.evaluate(
            staff: SchedulingTestFixtures.makeStaff(
                id: "pct-1",
                role: .pct,
                preferences: StaffPreferences(wantExtraShifts: false)
            ),
            shift: SchedulingTestFixtures.makeShift(role: .pct),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-02",
                weekday: .thursday,
                weekIndex: 0,
                runningStats: stats
            )
        )

        #expect(result.isEligible == false)
        #expect(result.rejectionReasons == [.pctWeeklyHardCapReached])
    }

    @Test
    func rnWeeklyHardCapExcludesWhenAtLimitWithoutRequest() {
        var stats = RunningScheduleStats()
        for date in ["2026-03-29", "2026-03-30", "2026-03-31"] {
            stats.recordAssignment(
                staffID: "rn-1",
                date: SchedulingTestFixtures.date(date),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(date)),
                weekIndex: 0
            )
        }

        let result = filter.evaluate(
            staff: SchedulingTestFixtures.makeStaff(
                id: "rn-1",
                role: .rn
            ),
            shift: SchedulingTestFixtures.makeShift(role: .rn),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-02",
                weekday: .thursday,
                weekIndex: 0,
                runningStats: stats
            )
        )

        #expect(result.isEligible == false)
        #expect(result.rejectionReasons == [.rnWeeklyHardCapReached])
    }

    @Test
    func requestedDayOnDoesNotOverrideRnWeeklyHardCap() {
        let date = SchedulingTestFixtures.date("2026-04-02")
        var stats = RunningScheduleStats()
        for workedDate in ["2026-03-29", "2026-03-30", "2026-03-31"] {
            stats.recordAssignment(
                staffID: "rn-1",
                date: SchedulingTestFixtures.date(workedDate),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(workedDate)),
                weekIndex: 0
            )
        }

        let result = filter.evaluate(
            staff: SchedulingTestFixtures.makeStaff(
                id: "rn-1",
                role: .rn,
                requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)]
            ),
            shift: SchedulingTestFixtures.makeShift(role: .rn),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-02",
                weekday: .thursday,
                weekIndex: 0,
                runningStats: stats
            )
        )

        #expect(result.isEligible == false)
        #expect(result.rejectionReasons == [.rnWeeklyHardCapReached])
    }

    @Test
    func rnNonRequestedDayIsReservedWhenWeeklyRequestedDaysFillTheCap() {
        let date = SchedulingTestFixtures.date("2026-04-02")

        let result = filter.evaluate(
            staff: SchedulingTestFixtures.makeStaff(
                id: "rn-1",
                role: .rn,
                requestedDaysOn: [
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-03-29"), shiftPreference: .any),
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-03-30"), shiftPreference: .any),
                    RequestedDayOn(date: SchedulingTestFixtures.date("2026-03-31"), shiftPreference: .any)
                ]
            ),
            shift: SchedulingTestFixtures.makeShift(role: .rn),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-02",
                weekday: .thursday
            )
        )

        #expect(result.isEligible == false)
        #expect(result.rejectionReasons == [.rnWeeklyHardCapReached])
    }

    @Test
    func requestedDayOnDoesNotOverridePctWeeklyHardCap() {
        let date = SchedulingTestFixtures.date("2026-04-02")
        var stats = RunningScheduleStats()
        for workedDate in ["2026-03-29", "2026-03-30", "2026-03-31", "2026-04-01"] {
            stats.recordAssignment(
                staffID: "pct-1",
                date: SchedulingTestFixtures.date(workedDate),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(workedDate)),
                weekIndex: 0
            )
        }

        let result = filter.evaluate(
            staff: SchedulingTestFixtures.makeStaff(
                id: "pct-1",
                role: .pct,
                requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)],
                preferences: StaffPreferences(wantExtraShifts: false)
            ),
            shift: SchedulingTestFixtures.makeShift(role: .pct),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-02",
                weekday: .thursday,
                weekIndex: 0,
                runningStats: stats
            )
        )

        #expect(result.isEligible == false)
        #expect(result.rejectionReasons == [.pctWeeklyHardCapReached])
    }
}
#endif
