import Foundation

struct AvailabilityEvaluation: Equatable, Sendable {
    var isAvailable: Bool
    var violationReason: RuleViolationReason?
    var alertReason: AlertReason?

    static var available: AvailabilityEvaluation {
        AvailabilityEvaluation(isAvailable: true, violationReason: nil, alertReason: nil)
    }

    static func blocked(_ reason: RuleViolationReason) -> AvailabilityEvaluation {
        AvailabilityEvaluation(isAvailable: false, violationReason: reason, alertReason: nil)
    }

    static func availableWithAlert(_ reason: AlertReason) -> AvailabilityEvaluation {
        AvailabilityEvaluation(isAvailable: true, violationReason: nil, alertReason: reason)
    }
}

struct AvailabilityRule {
    func evaluate(
        staff: Staff,
        date: Date,
        weekday: Weekday,
        fallbackMode: FallbackMode
    ) -> AvailabilityEvaluation {
        let normalizedDate = DateMath.startOfDay(date)
        let hasPTO = staff.unavailableDates.contains(normalizedDate)

        if hasPTO {
            switch fallbackMode {
            case .allowPTOOverrideWithAlert:
                return .availableWithAlert(.ptoOverriddenInFallback)
            case .disabled, .strictRespectPTO:
                return .blocked(.ptoBlocked)
            }
        }

        let isBlockedWeekday = staff.blockedDays.contains(weekday)
        if isBlockedWeekday && !hasDateToWorkOverride(staff: staff, date: normalizedDate) {
            return .blocked(.blockedWeekday)
        }

        return .available
    }

    private func hasDateToWorkOverride(staff: Staff, date: Date) -> Bool {
        staff.requestedDaysOn.contains { DateMath.startOfDay($0.date) == date }
    }
}
