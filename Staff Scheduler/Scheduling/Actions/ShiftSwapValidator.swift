import Foundation

struct ShiftSwapValidator {
    private let eligibilityKernel: EligibilityKernel

    init(eligibilityKernel: EligibilityKernel = EligibilityKernel()) {
        self.eligibilityKernel = eligibilityKernel
    }

    func evaluateSwapCandidate(
        staff: Staff,
        shift: EligibilityShift,
        dayContext: EligibilityDayContext
    ) -> EligibilityResult {
        eligibilityKernel.evaluate(staff: staff, shift: shift, dayContext: dayContext)
    }
}
