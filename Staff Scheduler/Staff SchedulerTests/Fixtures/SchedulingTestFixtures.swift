#if canImport(Testing)
import Foundation
@testable import Staff_Scheduler

enum SchedulingTestFixtures {
    static func date(_ isoDate: String) -> Date {
        try! DateMath.parseISODate(isoDate)
    }

    static func makeStaff(
        id: String = "rn-1",
        name: String = "Staff",
        role: Role = .rn,
        canOpen: Bool = true,
        canClose: Bool = true,
        isFloat: Bool = false,
        floatDays: [Weekday] = [],
        blockedDays: [Weekday] = [],
        unavailableDates: [Date] = [],
        requestedDaysOn: [RequestedDayOn] = [],
        preferences: StaffPreferences = StaffPreferences()
    ) -> Staff {
        Staff(
            id: id,
            name: name,
            role: role,
            canOpen: canOpen,
            canClose: canClose,
            isFloat: isFloat,
            floatDays: floatDays,
            blockedDays: blockedDays,
            unavailableDates: unavailableDates,
            requestedDaysOn: requestedDaysOn,
            preferences: preferences
        )
    }

    static func makeShift(
        role: Role = .rn,
        position: Int = 0,
        slotType: ShiftSlotType = .standard,
        isLockedAssignment: Bool = false,
        isLockValid: Bool = true,
        fallbackMode: FallbackMode = .disabled
    ) -> EligibilityShift {
        EligibilityShift(
            role: role,
            position: position,
            slotType: slotType,
            isLockedAssignment: isLockedAssignment,
            isLockValid: isLockValid,
            fallbackMode: fallbackMode
        )
    }

    static func makeDayContext(
        isoDate: String = "2026-04-01",
        weekday: Weekday = .wednesday,
        assignedStaffIDs: Set<String> = [],
        weekIndex: Int = 0,
        runningStats: RunningScheduleStats = RunningScheduleStats()
    ) -> EligibilityDayContext {
        EligibilityDayContext(
            date: date(isoDate),
            weekday: weekday,
            assignedStaffIDs: assignedStaffIDs,
            weekIndex: weekIndex,
            runningStats: runningStats
        )
    }

    static func makeDayConstraint(
        weekday: Weekday = .wednesday,
        rnCount: Int = 1,
        pctCount: Int = 1
    ) -> DailyConstraint {
        DailyConstraint(
            weekday: weekday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: rnCount),
                ShiftConstraint(role: .pct, count: pctCount)
            ]
        )
    }
}
#endif
