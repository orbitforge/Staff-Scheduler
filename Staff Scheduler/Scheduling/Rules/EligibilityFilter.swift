import Foundation

struct EligibilityFilter {
    private let availabilityRule: AvailabilityRule

    init(availabilityRule: AvailabilityRule = AvailabilityRule()) {
        self.availabilityRule = availabilityRule
    }

    func evaluate(
        staff: Staff,
        shift: EligibilityShift,
        dayContext: EligibilityDayContext
    ) -> EligibilityResult {
        if shift.isLockedAssignment && !shift.isLockValid {
            return .ineligible(.invalidLockAssignment)
        }

        if staff.role != shift.role {
            return .ineligible(.roleMismatch)
        }

        switch shift.slotType {
        case .opener where !staff.canOpen:
            return .ineligible(.missingOpenerQualification)
        case .closer where !staff.canClose:
            return .ineligible(.missingCloserQualification)
        case .standard, .opener, .closer:
            break
        }

        if dayContext.assignedStaffIDs.contains(staff.id) {
            return .ineligible(.alreadyAssignedSameDay)
        }

        let availabilityEvaluation = availabilityRule.evaluate(
            staff: staff,
            date: dayContext.date,
            weekday: dayContext.weekday,
            fallbackMode: shift.fallbackMode
        )

        if let reason = availabilityEvaluation.violationReason {
            return .ineligible(reason)
        }

        if let alertReason = availabilityEvaluation.alertReason {
            return .eligible(alerts: [alertReason])
        }

        return .eligible()
    }
}
