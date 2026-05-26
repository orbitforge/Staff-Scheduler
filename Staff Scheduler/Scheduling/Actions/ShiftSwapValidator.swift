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

    func evaluateAssignmentPlacement(
        staff: Staff,
        assignment: Assignment,
        on date: Date,
        assignedStaffIDs: Set<String>,
        weekIndex: Int = 0,
        runningStats: RunningScheduleStats = RunningScheduleStats()
    ) -> EligibilityResult {
        evaluateSwapCandidate(
            staff: staff,
            shift: EligibilityShift(
                role: assignment.role,
                position: assignment.position,
                slotType: assignment.slotType
            ),
            dayContext: EligibilityDayContext(
                date: date,
                weekday: DateMath.jsWeekday(for: date),
                assignedStaffIDs: assignedStaffIDs,
                weekIndex: weekIndex,
                runningStats: runningStats
            )
        )
    }
}
