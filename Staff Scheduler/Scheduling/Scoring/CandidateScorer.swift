import Foundation

struct CandidateScoringContext: Sendable {
    let date: Date
    let weekday: Weekday
    let weekIndex: Int
    let runningStats: RunningScheduleStats

    init(
        date: Date,
        scheduleStartDate: Date,
        weekStartsOn: Weekday = ScheduleConstants.weekStartsOn,
        runningStats: RunningScheduleStats
    ) {
        let normalizedDate = DateMath.startOfDay(date)
        self.date = normalizedDate
        self.weekday = DateMath.jsWeekday(for: normalizedDate)
        self.weekIndex = DateMath.weekIndex(
            for: normalizedDate,
            relativeTo: DateMath.startOfDay(scheduleStartDate),
            weekStartsOn: weekStartsOn
        )
        self.runningStats = runningStats
    }
}

struct CandidateScore: Equatable, Sendable {
    let weeklyShiftCount: Int
    let saturdayShiftCount: Int
    let requestedDayMatchRank: Int
    let consecutiveDayStreak: Int
}

struct ScoringCandidate: Sendable {
    let staff: Staff
    let shift: EligibilityShift
}

struct CandidateScorer {
    func score(staff: Staff, context: CandidateScoringContext) -> CandidateScore {
        CandidateScore(
            weeklyShiftCount: context.runningStats.shifts(for: staff.id, weekIndex: context.weekIndex),
            saturdayShiftCount: context.runningStats.saturdayShifts(for: staff.id),
            requestedDayMatchRank: requestedDayMatchRank(
                staff: staff,
                date: context.date,
                shift: nil
            ),
            consecutiveDayStreak: context.runningStats.consecutiveAssignedDaysEndingBefore(
                staffID: staff.id,
                date: context.date
            )
        )
    }

    private func score(candidate: ScoringCandidate, context: CandidateScoringContext) -> CandidateScore {
        CandidateScore(
            weeklyShiftCount: context.runningStats.shifts(for: candidate.staff.id, weekIndex: context.weekIndex),
            saturdayShiftCount: context.runningStats.saturdayShifts(for: candidate.staff.id),
            requestedDayMatchRank: requestedDayMatchRank(
                staff: candidate.staff,
                date: context.date,
                shift: candidate.shift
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
        candidates.sorted { lhs, rhs in
            let lhsScore = score(candidate: lhs, context: context)
            let rhsScore = score(candidate: rhs, context: context)

            if lhsScore.weeklyShiftCount != rhsScore.weeklyShiftCount {
                return lhsScore.weeklyShiftCount < rhsScore.weeklyShiftCount
            }

            if context.weekday == .saturday,
               lhsScore.saturdayShiftCount != rhsScore.saturdayShiftCount {
                return lhsScore.saturdayShiftCount < rhsScore.saturdayShiftCount
            }

            if lhsScore.requestedDayMatchRank != rhsScore.requestedDayMatchRank {
                return lhsScore.requestedDayMatchRank < rhsScore.requestedDayMatchRank
            }

            if lhsScore.consecutiveDayStreak != rhsScore.consecutiveDayStreak {
                return lhsScore.consecutiveDayStreak < rhsScore.consecutiveDayStreak
            }

            if lhs.staff.id != rhs.staff.id {
                return lhs.staff.id < rhs.staff.id
            }

            if lhs.staff.name != rhs.staff.name {
                return lhs.staff.name < rhs.staff.name
            }

            return lhs.shift.position < rhs.shift.position
        }
    }

    private func requestedDayMatchRank(staff: Staff, date: Date, shift: EligibilityShift?) -> Int {
        guard let requestedDay = staff.requestedDaysOn.first(where: {
            DateMath.startOfDay($0.date) == date
        }) else {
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
}
