import Foundation

struct CoverageRoleReport: Equatable, Sendable {
    var role: Role
    var requiredSlots: Int
    var filledSlots: Int
    var unfilledSlots: Int
    var availableStaffCount: Int
    var availabilityLimitedShortage: Int
    var assignmentGap: Int
}

struct CoverageDayReport: Equatable, Sendable {
    var date: Date
    var weekday: Weekday
    var isClosed: Bool
    var roleReports: [CoverageRoleReport]

    var requiredSlots: Int {
        roleReports.reduce(0) { $0 + $1.requiredSlots }
    }

    var filledSlots: Int {
        roleReports.reduce(0) { $0 + $1.filledSlots }
    }

    var unfilledSlots: Int {
        roleReports.reduce(0) { $0 + $1.unfilledSlots }
    }

    var availabilityLimitedShortage: Int {
        roleReports.reduce(0) { $0 + $1.availabilityLimitedShortage }
    }

    var assignmentGap: Int {
        roleReports.reduce(0) { $0 + $1.assignmentGap }
    }
}

struct CoverageValidationReport: Equatable, Sendable {
    var dayReports: [CoverageDayReport]

    var totalRequiredSlots: Int {
        dayReports.reduce(0) { $0 + $1.requiredSlots }
    }

    var totalFilledSlots: Int {
        dayReports.reduce(0) { $0 + $1.filledSlots }
    }

    var totalUnfilledSlots: Int {
        dayReports.reduce(0) { $0 + $1.unfilledSlots }
    }

    var totalAvailabilityLimitedShortage: Int {
        dayReports.reduce(0) { $0 + $1.availabilityLimitedShortage }
    }

    var totalAssignmentGap: Int {
        dayReports.reduce(0) { $0 + $1.assignmentGap }
    }
}

struct CoverageValidator {
    private let availabilityRule: AvailabilityRule

    init(availabilityRule: AvailabilityRule = AvailabilityRule()) {
        self.availabilityRule = availabilityRule
    }

    func validate(
        scheduleBlock: ScheduleBlock,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        fallbackMode: FallbackMode = .disabled
    ) -> CoverageValidationReport {
        let dayReports = scheduleBlock.days.map { daySchedule in
            validateDay(
                daySchedule: daySchedule,
                dailyConstraints: dailyConstraints,
                staffPool: staffPool,
                fallbackMode: fallbackMode
            )
        }

        return CoverageValidationReport(dayReports: dayReports)
    }

    private func validateDay(
        daySchedule: DaySchedule,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        fallbackMode: FallbackMode
    ) -> CoverageDayReport {
        guard let dayConstraint = dailyConstraints.first(where: { $0.weekday == daySchedule.dayOfWeek }) else {
            return CoverageDayReport(
                date: daySchedule.date,
                weekday: daySchedule.dayOfWeek,
                isClosed: daySchedule.isClosed,
                roleReports: []
            )
        }

        let requiredByRole = requiredSlotsByRole(from: dayConstraint.shiftConstraints)
        guard !requiredByRole.isEmpty else {
            return CoverageDayReport(
                date: daySchedule.date,
                weekday: daySchedule.dayOfWeek,
                isClosed: daySchedule.isClosed,
                roleReports: []
            )
        }

        let filledByRole = filledSlotsByRole(from: daySchedule.assignments)
        let roleReports = requiredByRole.keys.sorted { $0.rawValue < $1.rawValue }.map { role in
            let requiredSlots = requiredByRole[role, default: 0]
            let observedFilledSlots = filledByRole[role, default: 0]
            let filledSlots = min(requiredSlots, observedFilledSlots)
            let unfilledSlots = max(0, requiredSlots - filledSlots)
            let availableStaffCount = availableStaffCount(
                for: role,
                date: daySchedule.date,
                weekday: daySchedule.dayOfWeek,
                staffPool: staffPool,
                fallbackMode: fallbackMode
            )
            let availabilityLimitedShortage = max(0, requiredSlots - availableStaffCount)
            let assignmentGap = max(0, unfilledSlots - availabilityLimitedShortage)

            return CoverageRoleReport(
                role: role,
                requiredSlots: requiredSlots,
                filledSlots: filledSlots,
                unfilledSlots: unfilledSlots,
                availableStaffCount: availableStaffCount,
                availabilityLimitedShortage: availabilityLimitedShortage,
                assignmentGap: assignmentGap
            )
        }

        return CoverageDayReport(
            date: daySchedule.date,
            weekday: daySchedule.dayOfWeek,
            isClosed: daySchedule.isClosed,
            roleReports: roleReports
        )
    }

    private func requiredSlotsByRole(from shiftConstraints: [ShiftConstraint]) -> [Role: Int] {
        var counts: [Role: Int] = [:]

        for shiftConstraint in shiftConstraints where shiftConstraint.count > 0 {
            counts[shiftConstraint.role, default: 0] += shiftConstraint.count
        }

        return counts
    }

    private func filledSlotsByRole(from assignments: [Assignment]) -> [Role: Int] {
        var counts: [Role: Int] = [:]

        for assignment in assignments where !assignment.isUnfilled {
            counts[assignment.role, default: 0] += 1
        }

        return counts
    }

    private func availableStaffCount(
        for role: Role,
        date: Date,
        weekday: Weekday,
        staffPool: [Staff],
        fallbackMode: FallbackMode
    ) -> Int {
        staffPool.reduce(into: 0) { count, staff in
            guard staff.role == role else {
                return
            }

            let evaluation = availabilityRule.evaluate(
                staff: staff,
                date: date,
                weekday: weekday,
                fallbackMode: fallbackMode
            )

            if evaluation.violationReason == nil {
                count += 1
            }
        }
    }
}
