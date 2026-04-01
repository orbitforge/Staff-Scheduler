import Foundation

struct ScheduleGenerator {
    private let dayAssignmentGenerator: DayAssignmentGenerator

    init(dayAssignmentGenerator: DayAssignmentGenerator = DayAssignmentGenerator()) {
        self.dayAssignmentGenerator = dayAssignmentGenerator
    }

    func generateScheduleBlock(
        startingAt startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        dayAssignmentGenerator.generateScheduleBlockStartingAt(
            startDate,
            dayCount: dayCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )
    }

    func generateScheduleBlock(
        startingAt startDate: Date,
        weekCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        dayAssignmentGenerator.generateScheduleBlockStartingAt(
            startDate,
            weekCount: weekCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )
    }
}

struct DayAssignmentGenerator {
    private let eligibilityKernel: EligibilityKernel
    private let candidateScorer: CandidateScorer

    init(
        eligibilityKernel: EligibilityKernel = EligibilityKernel(),
        candidateScorer: CandidateScorer = CandidateScorer()
    ) {
        self.eligibilityKernel = eligibilityKernel
        self.candidateScorer = candidateScorer
    }

    func evaluateCandidate(
        staff: Staff,
        shift: EligibilityShift,
        dayContext: EligibilityDayContext
    ) -> EligibilityResult {
        eligibilityKernel.evaluate(staff: staff, shift: shift, dayContext: dayContext)
    }

    func rankEligibleCandidates(
        _ eligibleStaff: [Staff],
        shift: EligibilityShift,
        scoringContext: CandidateScoringContext
    ) -> [Staff] {
        let candidates = eligibleStaff.map { staff in
            ScoringCandidate(staff: staff, shift: shift)
        }

        return candidateScorer.rank(candidates, context: scoringContext).map(\.staff)
    }

    func selectBestCandidate(
        from staffPool: [Staff],
        shift: EligibilityShift,
        dayContext: EligibilityDayContext,
        scoringContext: CandidateScoringContext
    ) -> Staff? {
        let eligibleStaff = staffPool.filter { staff in
            evaluateCandidate(staff: staff, shift: shift, dayContext: dayContext).isEligible
        }

        return rankEligibleCandidates(
            eligibleStaff,
            shift: shift,
            scoringContext: scoringContext
        ).first
    }

    func generateAssignmentsForDay(
        shifts: [EligibilityShift],
        date: Date,
        staffPool: [Staff],
        accumulator: inout ScheduleStateAccumulator
    ) -> [Assignment] {
        let normalizedDate = DateMath.startOfDay(date)
        let orderedShifts = shifts.sorted { lhs, rhs in
            if lhs.position != rhs.position {
                return lhs.position < rhs.position
            }

            if lhs.slotType != rhs.slotType {
                return lhs.slotType.rawValue < rhs.slotType.rawValue
            }

            return lhs.role.rawValue < rhs.role.rawValue
        }

        var assignments: [Assignment] = []
        assignments.reserveCapacity(orderedShifts.count)

        for shift in orderedShifts {
            let selectedStaff = selectBestCandidate(
                from: staffPool,
                shift: shift,
                dayContext: accumulator.dayContext(for: normalizedDate),
                scoringContext: accumulator.scoringContext(for: normalizedDate)
            )

            let assignment: Assignment
            if let selectedStaff {
                assignment = Assignment(
                    role: shift.role,
                    position: shift.position,
                    staffId: selectedStaff.id,
                    staffName: selectedStaff.name
                )
            } else {
                assignment = .unfilled(role: shift.role, position: shift.position)
            }

            assignments.append(assignment)
            accumulator.recordAssignment(assignment, on: normalizedDate)
        }

        return assignments
    }

    func generateDayScheduleForDate(
        date: Date,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        accumulator: inout ScheduleStateAccumulator
    ) -> DaySchedule {
        let normalizedDate = DateMath.startOfDay(date)
        let weekday = DateMath.jsWeekday(for: normalizedDate)

        guard let constraint = dailyConstraints.first(where: { $0.weekday == weekday }) else {
            return DaySchedule(
                date: normalizedDate,
                dayOfWeek: weekday,
                isClosed: true,
                assignments: []
            )
        }

        let shifts = shiftsToFill(from: constraint)
        guard !shifts.isEmpty else {
            return DaySchedule(
                date: normalizedDate,
                dayOfWeek: weekday,
                isClosed: true,
                assignments: []
            )
        }

        let assignments = generateAssignmentsForDay(
            shifts: shifts,
            date: normalizedDate,
            staffPool: staffPool,
            accumulator: &accumulator
        )

        return DaySchedule(
            date: normalizedDate,
            dayOfWeek: weekday,
            isClosed: false,
            assignments: assignments
        )
    }

    func generateDaySchedulesStartingAt(
        _ startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        accumulator: inout ScheduleStateAccumulator
    ) -> [DaySchedule] {
        guard dayCount > 0 else {
            return []
        }

        let normalizedStartDate = DateMath.startOfDay(startDate)
        var schedules: [DaySchedule] = []
        schedules.reserveCapacity(dayCount)

        for dayOffset in 0..<dayCount {
            let date = DateMath.addDays(dayOffset, to: normalizedStartDate)
            let daySchedule = generateDayScheduleForDate(
                date: date,
                dailyConstraints: dailyConstraints,
                staffPool: staffPool,
                accumulator: &accumulator
            )
            schedules.append(daySchedule)
        }

        return schedules
    }

    func generateScheduleBlockStartingAt(
        _ startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        let normalizedStartDate = DateMath.startOfDay(startDate)
        guard dayCount > 0 else {
            return ScheduleBlock(startDate: normalizedStartDate, weeks: 0, days: [])
        }

        var accumulator = ScheduleStateAccumulator(scheduleStartDate: normalizedStartDate)
        let days = generateDaySchedulesStartingAt(
            normalizedStartDate,
            dayCount: dayCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            accumulator: &accumulator
        )
        let weeks = (dayCount + 6) / 7

        return ScheduleBlock(startDate: normalizedStartDate, weeks: weeks, days: days)
    }

    func generateScheduleBlockStartingAt(
        _ startDate: Date,
        weekCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        guard weekCount > 0 else {
            return ScheduleBlock(startDate: startDate, weeks: 0, days: [])
        }

        let dayCount = weekCount * 7
        var block = generateScheduleBlockStartingAt(
            startDate,
            dayCount: dayCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )
        block.weeks = weekCount
        return block
    }

    private func shiftsToFill(from constraint: DailyConstraint) -> [EligibilityShift] {
        var shifts: [EligibilityShift] = []

        for shiftConstraint in constraint.shiftConstraints {
            guard shiftConstraint.count > 0 else {
                continue
            }

            for position in 0..<shiftConstraint.count {
                shifts.append(
                    EligibilityShift(
                        role: shiftConstraint.role,
                        position: position
                    )
                )
            }
        }

        return shifts
    }
}
