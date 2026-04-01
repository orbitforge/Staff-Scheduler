import Foundation

struct EligibilityKernel {
    private let eligibilityFilter: EligibilityFilter

    init(eligibilityFilter: EligibilityFilter = EligibilityFilter()) {
        self.eligibilityFilter = eligibilityFilter
    }

    func evaluate(
        staff: Staff,
        shift: EligibilityShift,
        dayContext: EligibilityDayContext
    ) -> EligibilityResult {
        eligibilityFilter.evaluate(staff: staff, shift: shift, dayContext: dayContext)
    }
}
