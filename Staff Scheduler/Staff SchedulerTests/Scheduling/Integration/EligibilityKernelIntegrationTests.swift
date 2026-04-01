#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct EligibilityKernelIntegrationTests {
    @Test
    func generationAndSwapPathsUseSharedKernelAndReturnSameResult() {
        let kernel = EligibilityKernel()
        let generator = DayAssignmentGenerator(eligibilityKernel: kernel)
        let swapValidator = ShiftSwapValidator(eligibilityKernel: kernel)

        let shift = SchedulingTestFixtures.makeShift(role: .rn, slotType: .opener)
        let staff = SchedulingTestFixtures.makeStaff(id: "rn-12", role: .rn, canOpen: true)
        let context = SchedulingTestFixtures.makeDayContext(
            isoDate: "2026-04-06",
            weekday: .monday,
            assignedStaffIDs: []
        )

        let generationResult = generator.evaluateCandidate(staff: staff, shift: shift, dayContext: context)
        let swapResult = swapValidator.evaluateSwapCandidate(staff: staff, shift: shift, dayContext: context)

        #expect(generationResult == swapResult)
    }
}
#endif
