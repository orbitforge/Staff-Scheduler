import Foundation

enum RuleViolationReason: String, Codable, Equatable, Sendable {
    case invalidLockAssignment
    case roleMismatch
    case missingOpenerQualification
    case missingCloserQualification
    case alreadyAssignedSameDay
    case rnWeeklyHardCapReached
    case pctWeeklyHardCapReached
    case ptoBlocked
    case blockedWeekday
}

enum AlertReason: String, Codable, Equatable, Sendable {
    case ptoOverriddenInFallback
}

enum FallbackMode: String, Codable, Equatable, Sendable {
    case disabled
    case strictRespectPTO
    case allowPTOOverrideWithAlert
}

enum ShiftSlotType: String, Codable, Equatable, Sendable {
    case standard
    case opener
    case closer

    static func generatedSlotType(for weekday: Weekday, position: Int) -> ShiftSlotType {
        if position == 0 {
            return .opener
        }

        switch weekday {
        case .tuesday where position == 2,
             .thursday where position == 2,
             .saturday where position == 2:
            return .closer
        case .monday where position == 5,
             .wednesday where position == 5,
             .friday where position == 5:
            return .closer
        default:
            return .standard
        }
    }
}

struct EligibilityShift: Equatable, Sendable {
    var role: Role
    var position: Int
    var slotType: ShiftSlotType
    var isLockedAssignment: Bool
    var isLockValid: Bool
    var fallbackMode: FallbackMode

    init(
        role: Role,
        position: Int,
        slotType: ShiftSlotType = .standard,
        isLockedAssignment: Bool = false,
        isLockValid: Bool = true,
        fallbackMode: FallbackMode = .disabled
    ) {
        self.role = role
        self.position = position
        self.slotType = slotType
        self.isLockedAssignment = isLockedAssignment
        self.isLockValid = isLockValid
        self.fallbackMode = fallbackMode
    }
}

struct EligibilityDayContext: Equatable, Sendable {
    var date: Date
    var weekday: Weekday
    var assignedStaffIDs: Set<String>
    var weekIndex: Int
    var runningStats: RunningScheduleStats

    init(
        date: Date,
        weekday: Weekday,
        assignedStaffIDs: Set<String> = [],
        weekIndex: Int = 0,
        runningStats: RunningScheduleStats = RunningScheduleStats()
    ) {
        self.date = DateMath.startOfDay(date)
        self.weekday = weekday
        self.assignedStaffIDs = assignedStaffIDs
        self.weekIndex = weekIndex
        self.runningStats = runningStats
    }
}

struct EligibilityResult: Equatable, Sendable {
    var isEligible: Bool
    var rejectionReasons: [RuleViolationReason]
    var alerts: [AlertReason]

    static func eligible(alerts: [AlertReason] = []) -> EligibilityResult {
        EligibilityResult(isEligible: true, rejectionReasons: [], alerts: alerts)
    }

    static func ineligible(_ reason: RuleViolationReason) -> EligibilityResult {
        EligibilityResult(isEligible: false, rejectionReasons: [reason], alerts: [])
    }
}

struct AvailabilityTruthRow: Equatable, Sendable {
    var hasPTO: Bool
    var hasBlockedWeekday: Bool
    var hasDateToWorkOverride: Bool
    var fallbackMode: FallbackMode
    var isEligible: Bool
    var violationReason: RuleViolationReason?
    var alertReason: AlertReason?
}

enum SchedulingPolicyPhase0 {
    static let precedence: [RuleViolationReason] = [
        .invalidLockAssignment,
        .roleMismatch,
        .missingOpenerQualification,
        .missingCloserQualification,
        .alreadyAssignedSameDay,
        .rnWeeklyHardCapReached,
        .pctWeeklyHardCapReached,
        .ptoBlocked,
        .blockedWeekday
    ]

    static let fallbackNonNegotiableRules: Set<RuleViolationReason> = [
        .roleMismatch,
        .missingOpenerQualification,
        .missingCloserQualification,
        .alreadyAssignedSameDay,
        .rnWeeklyHardCapReached,
        .pctWeeklyHardCapReached
    ]

    static let deterministicTieBreakRules: [String] = [
        "staff.id ascending",
        "staff.name ascending",
        "shift.position ascending"
    ]

    static let manualScheduleInvalidatingInputs: [String] = [
        "staff.role",
        "staff.canOpen",
        "staff.canClose",
        "staff.blockedDays",
        "staff.unavailableDates",
        "staff.requestedDaysOn",
        "dailyConstraints.shiftConstraints",
        "shiftHoursConfig"
    ]

    static let availabilityTruthTable: [AvailabilityTruthRow] = [
        AvailabilityTruthRow(
            hasPTO: true,
            hasBlockedWeekday: false,
            hasDateToWorkOverride: false,
            fallbackMode: .disabled,
            isEligible: false,
            violationReason: .ptoBlocked,
            alertReason: nil
        ),
        AvailabilityTruthRow(
            hasPTO: true,
            hasBlockedWeekday: true,
            hasDateToWorkOverride: true,
            fallbackMode: .disabled,
            isEligible: false,
            violationReason: .ptoBlocked,
            alertReason: nil
        ),
        AvailabilityTruthRow(
            hasPTO: true,
            hasBlockedWeekday: true,
            hasDateToWorkOverride: true,
            fallbackMode: .strictRespectPTO,
            isEligible: false,
            violationReason: .ptoBlocked,
            alertReason: nil
        ),
        AvailabilityTruthRow(
            hasPTO: true,
            hasBlockedWeekday: false,
            hasDateToWorkOverride: false,
            fallbackMode: .allowPTOOverrideWithAlert,
            isEligible: true,
            violationReason: nil,
            alertReason: .ptoOverriddenInFallback
        ),
        AvailabilityTruthRow(
            hasPTO: false,
            hasBlockedWeekday: true,
            hasDateToWorkOverride: false,
            fallbackMode: .disabled,
            isEligible: false,
            violationReason: .blockedWeekday,
            alertReason: nil
        ),
        AvailabilityTruthRow(
            hasPTO: false,
            hasBlockedWeekday: true,
            hasDateToWorkOverride: true,
            fallbackMode: .disabled,
            isEligible: true,
            violationReason: nil,
            alertReason: nil
        ),
        AvailabilityTruthRow(
            hasPTO: false,
            hasBlockedWeekday: false,
            hasDateToWorkOverride: false,
            fallbackMode: .disabled,
            isEligible: true,
            violationReason: nil,
            alertReason: nil
        )
    ]
}
