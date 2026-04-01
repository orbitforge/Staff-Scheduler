#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct AvailabilityRuleTests {
    private let rule = AvailabilityRule()

    @Test
    func ptoBlocksAssignment() {
        let date = SchedulingTestFixtures.date("2026-04-07")
        let staff = SchedulingTestFixtures.makeStaff(
            unavailableDates: [date]
        )

        let result = rule.evaluate(
            staff: staff,
            date: date,
            weekday: .tuesday,
            fallbackMode: .disabled
        )

        #expect(result.isAvailable == false)
        #expect(result.violationReason == .ptoBlocked)
    }

    @Test
    func blockedWeekdayBlocksAssignment() {
        let date = SchedulingTestFixtures.date("2026-04-08")
        let staff = SchedulingTestFixtures.makeStaff(
            blockedDays: [.wednesday]
        )

        let result = rule.evaluate(
            staff: staff,
            date: date,
            weekday: .wednesday,
            fallbackMode: .disabled
        )

        #expect(result.isAvailable == false)
        #expect(result.violationReason == .blockedWeekday)
    }

    @Test
    func dateToWorkOverridePermitsAssignmentOnBlockedWeekday() {
        let date = SchedulingTestFixtures.date("2026-04-08")
        let staff = SchedulingTestFixtures.makeStaff(
            blockedDays: [.wednesday],
            requestedDaysOn: [RequestedDayOn(date: date)]
        )

        let result = rule.evaluate(
            staff: staff,
            date: date,
            weekday: .wednesday,
            fallbackMode: .disabled
        )

        #expect(result.isAvailable)
        #expect(result.violationReason == nil)
    }

    @Test
    func ptoAndOverrideSameDayStillBlocksInNormalPath() {
        let date = SchedulingTestFixtures.date("2026-04-08")
        let staff = SchedulingTestFixtures.makeStaff(
            blockedDays: [.wednesday],
            unavailableDates: [date],
            requestedDaysOn: [RequestedDayOn(date: date)]
        )

        let result = rule.evaluate(
            staff: staff,
            date: date,
            weekday: .wednesday,
            fallbackMode: .disabled
        )

        #expect(result.isAvailable == false)
        #expect(result.violationReason == .ptoBlocked)
    }
}
#endif
