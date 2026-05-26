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

        if let weeklyHardCap = staff.preferences.weeklyHardCap(for: staff.role) {
            let weeklyShiftCount = dayContext.runningStats.shifts(for: staff.id, weekIndex: dayContext.weekIndex)

            if staff.role == .rn {
                let requestedDaysThisWeek = requestedDaysThisWeekCount(for: staff, date: dayContext.date)

                if staff.hasRequestedDay(on: dayContext.date) {
                    if weeklyShiftCount >= weeklyHardCap {
                        return .ineligible(.rnWeeklyHardCapReached)
                    }
                } else if weeklyShiftCount >= max(0, weeklyHardCap - requestedDaysThisWeek) {
                    return .ineligible(.rnWeeklyHardCapReached)
                }
            } else if weeklyShiftCount >= weeklyHardCap,
                      staff.preferences.wantExtraShifts == false {
                return .ineligible(.pctWeeklyHardCapReached)
            }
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

    private func requestedDaysThisWeekCount(for staff: Staff, date: Date) -> Int {
        staff.requestedDaysOn.filter { requestedDay in
            DateMath.weekIndex(
                for: requestedDay.date,
                relativeTo: date,
                weekStartsOn: ScheduleConstants.weekStartsOn
            ) == 0
        }.count
    }
}
