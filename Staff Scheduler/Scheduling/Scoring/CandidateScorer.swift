import Foundation

struct CandidateScoringContext: Sendable {
    let date: Date
    let weekday: Weekday
    let weekIndex: Int
    let weekStartDate: Date
    let weekEndDate: Date
    let tieBreakSeed: Int
    let runningStats: RunningScheduleStats

    init(
        date: Date,
        scheduleStartDate: Date,
        weekStartsOn: Weekday = ScheduleConstants.weekStartsOn,
        tieBreakSeed: Int = 0,
        runningStats: RunningScheduleStats
    ) {
        let normalizedDate = DateMath.startOfDay(date)
        self.date = normalizedDate
        self.weekday = DateMath.jsWeekday(for: normalizedDate)
        self.weekStartDate = DateMath.startOfWeek(for: normalizedDate, weekStartsOn: weekStartsOn)
        self.weekEndDate = DateMath.addDays(6, to: weekStartDate)
        self.weekIndex = DateMath.weekIndex(
            for: normalizedDate,
            relativeTo: DateMath.startOfDay(scheduleStartDate),
            weekStartsOn: weekStartsOn
        )
        self.tieBreakSeed = max(0, tieBreakSeed)
        self.runningStats = runningStats
    }
}

struct CandidateScore: Equatable, Sendable {
    let weeklyTargetUrgencyRank: Int
    let weeklyTargetRank: Int
    let weeklyShiftCount: Int
    let weeklyOpenerCount: Int
    let weeklyCloserCount: Int
    let totalOpenerCount: Int
    let totalCloserCount: Int
    let saturdayShiftCount: Int
    let fridayShiftCount: Int
    let requestedDayMatchRank: Int
    let closeThenOpenFatigueRank: Int
    let repeatedPatternRank: Int
    let mondaySaturdayOffBalanceRank: Int
    let consecutiveDayStreak: Int
}

struct ScoringCandidate: Sendable {
    let staff: Staff
    let shift: EligibilityShift
}

struct CandidateScorer {
    func score(staff: Staff, context: CandidateScoringContext) -> CandidateScore {
        let weeklyShiftCount = context.runningStats.shifts(for: staff.id, weekIndex: context.weekIndex)
        return CandidateScore(
            weeklyTargetUrgencyRank: weeklyTargetUrgencyRank(for: staff, weeklyShiftCount: weeklyShiftCount, context: context),
            weeklyTargetRank: weeklyTargetRank(for: staff, weeklyShiftCount: weeklyShiftCount),
            weeklyShiftCount: weeklyShiftCount,
            weeklyOpenerCount: context.runningStats.weeklyOpeners(for: staff.id, weekIndex: context.weekIndex),
            weeklyCloserCount: context.runningStats.weeklyClosers(for: staff.id, weekIndex: context.weekIndex),
            totalOpenerCount: context.runningStats.totalOpeners(for: staff.id),
            totalCloserCount: context.runningStats.totalClosers(for: staff.id),
            saturdayShiftCount: context.runningStats.saturdayShifts(for: staff.id),
            fridayShiftCount: context.runningStats.fridayShifts(for: staff.id),
            requestedDayMatchRank: requestedDayMatchRank(
                staff: staff,
                date: context.date,
                shift: nil
            ),
            closeThenOpenFatigueRank: 0,
            repeatedPatternRank: 0,
            mondaySaturdayOffBalanceRank: mondaySaturdayOffBalanceRank(
                staff: staff,
                context: context
            ),
            consecutiveDayStreak: context.runningStats.consecutiveAssignedDaysEndingBefore(
                staffID: staff.id,
                date: context.date
            )
        )
    }

    private func score(candidate: ScoringCandidate, context: CandidateScoringContext) -> CandidateScore {
        let weeklyShiftCount = context.runningStats.shifts(for: candidate.staff.id, weekIndex: context.weekIndex)
        return CandidateScore(
            weeklyTargetUrgencyRank: weeklyTargetUrgencyRank(for: candidate.staff, weeklyShiftCount: weeklyShiftCount, context: context),
            weeklyTargetRank: weeklyTargetRank(for: candidate.staff, weeklyShiftCount: weeklyShiftCount),
            weeklyShiftCount: weeklyShiftCount,
            weeklyOpenerCount: context.runningStats.weeklyOpeners(for: candidate.staff.id, weekIndex: context.weekIndex),
            weeklyCloserCount: context.runningStats.weeklyClosers(for: candidate.staff.id, weekIndex: context.weekIndex),
            totalOpenerCount: context.runningStats.totalOpeners(for: candidate.staff.id),
            totalCloserCount: context.runningStats.totalClosers(for: candidate.staff.id),
            saturdayShiftCount: context.runningStats.saturdayShifts(for: candidate.staff.id),
            fridayShiftCount: context.runningStats.fridayShifts(for: candidate.staff.id),
            requestedDayMatchRank: requestedDayMatchRank(
                staff: candidate.staff,
                date: context.date,
                shift: candidate.shift
            ),
            closeThenOpenFatigueRank: closeThenOpenFatigueRank(
                candidate: candidate,
                context: context
            ),
            repeatedPatternRank: repeatedPatternRank(
                candidate: candidate,
                context: context
            ),
            mondaySaturdayOffBalanceRank: mondaySaturdayOffBalanceRank(
                staff: candidate.staff,
                context: context
            ),
            consecutiveDayStreak: context.runningStats.consecutiveAssignedDaysEndingBefore(
                staffID: candidate.staff.id,
                date: context.date
            )
        )
    }

    func rank(
        _ candidates: [ScoringCandidate],
        context: CandidateScoringContext
    ) -> [ScoringCandidate] {
        candidates
            .enumerated()
            .sorted { lhs, rhs in
                let lhsScore = score(candidate: lhs.element, context: context)
                let rhsScore = score(candidate: rhs.element, context: context)
                let isPCTShift = lhs.element.shift.role == .pct

                if isPCTShift == false,
                   lhsScore.requestedDayMatchRank != rhsScore.requestedDayMatchRank {
                    return lhsScore.requestedDayMatchRank < rhsScore.requestedDayMatchRank
                }

                if isPCTShift == false {
                    if context.weekday == .friday,
                       lhsScore.fridayShiftCount != rhsScore.fridayShiftCount {
                        return lhsScore.fridayShiftCount < rhsScore.fridayShiftCount
                    }

                    if context.weekday == .saturday,
                       lhsScore.saturdayShiftCount != rhsScore.saturdayShiftCount {
                        return lhsScore.saturdayShiftCount < rhsScore.saturdayShiftCount
                    }

                    if lhsScore.mondaySaturdayOffBalanceRank != rhsScore.mondaySaturdayOffBalanceRank {
                        return lhsScore.mondaySaturdayOffBalanceRank < rhsScore.mondaySaturdayOffBalanceRank
                    }
                }

                if isPCTShift {
                    switch lhs.element.shift.slotType {
                    case .opener:
                        if lhsScore.totalOpenerCount != rhsScore.totalOpenerCount {
                            return lhsScore.totalOpenerCount < rhsScore.totalOpenerCount
                        }
                        if lhsScore.weeklyOpenerCount != rhsScore.weeklyOpenerCount {
                            return lhsScore.weeklyOpenerCount < rhsScore.weeklyOpenerCount
                        }
                        if lhsScore.closeThenOpenFatigueRank != rhsScore.closeThenOpenFatigueRank {
                            return lhsScore.closeThenOpenFatigueRank < rhsScore.closeThenOpenFatigueRank
                        }
                    case .closer:
                        if lhsScore.totalCloserCount != rhsScore.totalCloserCount {
                            return lhsScore.totalCloserCount < rhsScore.totalCloserCount
                        }
                        if lhsScore.weeklyCloserCount != rhsScore.weeklyCloserCount {
                            return lhsScore.weeklyCloserCount < rhsScore.weeklyCloserCount
                        }
                    case .standard:
                        break
                    }

                    if lhsScore.weeklyTargetUrgencyRank != rhsScore.weeklyTargetUrgencyRank {
                        return lhsScore.weeklyTargetUrgencyRank < rhsScore.weeklyTargetUrgencyRank
                    }

                    if lhsScore.repeatedPatternRank != rhsScore.repeatedPatternRank {
                        return lhsScore.repeatedPatternRank < rhsScore.repeatedPatternRank
                    }
                }

                if isPCTShift,
                   lhsScore.requestedDayMatchRank != rhsScore.requestedDayMatchRank {
                    return lhsScore.requestedDayMatchRank < rhsScore.requestedDayMatchRank
                }

                if isPCTShift == false,
                   lhsScore.weeklyTargetUrgencyRank != rhsScore.weeklyTargetUrgencyRank {
                    return lhsScore.weeklyTargetUrgencyRank < rhsScore.weeklyTargetUrgencyRank
                }

                if lhsScore.weeklyTargetRank != rhsScore.weeklyTargetRank {
                    return lhsScore.weeklyTargetRank < rhsScore.weeklyTargetRank
                }

                if lhsScore.weeklyShiftCount != rhsScore.weeklyShiftCount {
                    return lhsScore.weeklyShiftCount < rhsScore.weeklyShiftCount
                }

                if isPCTShift {
                    if context.weekday == .friday,
                       lhsScore.fridayShiftCount != rhsScore.fridayShiftCount {
                        return lhsScore.fridayShiftCount < rhsScore.fridayShiftCount
                    }

                    if context.weekday == .saturday,
                       lhsScore.saturdayShiftCount != rhsScore.saturdayShiftCount {
                        return lhsScore.saturdayShiftCount < rhsScore.saturdayShiftCount
                    }

                    if lhsScore.mondaySaturdayOffBalanceRank != rhsScore.mondaySaturdayOffBalanceRank {
                        return lhsScore.mondaySaturdayOffBalanceRank < rhsScore.mondaySaturdayOffBalanceRank
                    }
                }

                if lhsScore.consecutiveDayStreak != rhsScore.consecutiveDayStreak {
                    return lhsScore.consecutiveDayStreak < rhsScore.consecutiveDayStreak
                }

                if context.tieBreakSeed == 0 {
                    if lhs.element.staff.id != rhs.element.staff.id {
                        return lhs.element.staff.id < rhs.element.staff.id
                    }

                    if lhs.element.staff.name != rhs.element.staff.name {
                        return lhs.element.staff.name < rhs.element.staff.name
                    }

                    return lhs.element.shift.position < rhs.element.shift.position
                }

                return rotatedIndex(
                    lhs.offset,
                    count: candidates.count,
                    seed: context.tieBreakSeed
                ) < rotatedIndex(
                    rhs.offset,
                    count: candidates.count,
                    seed: context.tieBreakSeed
                )
            }
            .map(\.element)
    }

    private func rotatedIndex(_ index: Int, count: Int, seed: Int) -> Int {
        guard count > 0 else {
            return index
        }

        return (index - (seed % count) + count) % count
    }

    private func weeklyTargetRank(for staff: Staff, weeklyShiftCount: Int) -> Int {
        let weeklyTarget = staff.preferences.weeklyTarget(for: staff.role)

        switch staff.role {
        case .rn:
            return weeklyShiftCount > weeklyTarget ? 1 : 0
        case .pct:
            if weeklyShiftCount < weeklyTarget {
                return 0
            }

            return staff.preferences.wantExtraShifts ? 1 : 2
        }
    }

    private func weeklyTargetUrgencyRank(
        for staff: Staff,
        weeklyShiftCount: Int,
        context: CandidateScoringContext
    ) -> Int {
        let weeklyTarget = staff.preferences.weeklyTarget(for: staff.role)
        guard weeklyShiftCount < weeklyTarget else {
            return staff.preferences.wantExtraShifts ? 2 : 3
        }

        guard staff.role == .pct else {
            return 1
        }

        let remainingNeededShifts = weeklyTarget - weeklyShiftCount
        let remainingFeasibleWorkdays = remainingFeasibleWorkdaysInWeek(
            for: staff,
            context: context
        )

        guard remainingFeasibleWorkdays > 0 else {
            return 1
        }

        return remainingNeededShifts >= remainingFeasibleWorkdays ? 0 : 1
    }

    private func remainingFeasibleWorkdaysInWeek(
        for staff: Staff,
        context: CandidateScoringContext
    ) -> Int {
        (0...6).reduce(0) { count, offset in
            let date = DateMath.addDays(offset, to: context.weekStartDate)
            let weekday = DateMath.jsWeekday(for: date)

            guard context.runningStats.hasAssignment(staffID: staff.id, on: date) == false else {
                return count
            }

            guard isFeasibleWorkday(for: staff, date: date, weekday: weekday) else {
                return count
            }

            return count + 1
        }
    }

    private func isFeasibleWorkday(for staff: Staff, date: Date, weekday: Weekday) -> Bool {
        let normalizedDate = DateMath.startOfDay(date)

        if staff.unavailableDates.contains(normalizedDate) {
            return false
        }

        if staff.blockedDays.contains(weekday) && staff.hasRequestedDay(on: normalizedDate) == false {
            return false
        }

        return true
    }

    private func requestedDayMatchRank(staff: Staff, date: Date, shift: EligibilityShift?) -> Int {
        guard let requestedDay = staff.requestedDay(on: date) else {
            return 1
        }

        switch requestedDay.shiftPreference {
        case .any:
            return 0
        case .open:
            return shift?.slotType == .opener ? 0 : 1
        case .close:
            return shift?.slotType == .closer ? 0 : 1
        }
    }

    private func mondaySaturdayOffBalanceRank(
        staff: Staff,
        context: CandidateScoringContext
    ) -> Int {
        guard staff.preferences.wantExtraShifts == false,
              context.weekday == .saturday else {
            return 0
        }

        let mondayDate = DateMath.addDays(-5, to: context.date)
        guard DateMath.jsWeekday(for: mondayDate) == .monday else {
            return 0
        }

        return context.runningStats.hasAssignment(staffID: staff.id, on: mondayDate) ? 1 : 0
    }

    private func closeThenOpenFatigueRank(
        candidate: ScoringCandidate,
        context: CandidateScoringContext
    ) -> Int {
        guard candidate.staff.role == .pct,
              candidate.shift.slotType == .opener else {
            return 0
        }

        return context.runningStats.closedOnPreviousDay(staffID: candidate.staff.id, date: context.date) ? 1 : 0
    }

    private func repeatedPatternRank(
        candidate: ScoringCandidate,
        context: CandidateScoringContext
    ) -> Int {
        guard candidate.staff.role == .pct else {
            return 0
        }

        return context.runningStats.repeatedPatternCount(
            for: candidate.staff.id,
            weekday: context.weekday,
            role: candidate.shift.role,
            position: candidate.shift.position,
            slotType: candidate.shift.slotType
        )
    }
}
