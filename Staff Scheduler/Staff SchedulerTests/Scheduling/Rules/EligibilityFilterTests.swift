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
}
#endif
