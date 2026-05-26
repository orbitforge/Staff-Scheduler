import Foundation

private struct AssignmentSlotKey: Hashable {
    let role: Role
    let position: Int
}

private struct WeekendAssignmentReference: Hashable {
    let dayIndex: Int
    let assignmentIndex: Int
}

private struct WeekendSwapCandidate {
    let reference: WeekendAssignmentReference
    let breaksBlock: Bool
}

private enum ScheduleGenerationOrdering {
    case chronological
    case saturdayFirst
}

struct ScheduleGenerator {
    private let dayAssignmentGenerator: DayAssignmentGenerator
    private let rnWeeklyDistributionValidator: RNWeeklyDistributionValidator
    private let maxRNWeeklyDistributionAttempts: Int

    init(
        dayAssignmentGenerator: DayAssignmentGenerator = DayAssignmentGenerator(),
        rnWeeklyDistributionValidator: RNWeeklyDistributionValidator = RNWeeklyDistributionValidator(),
        maxRNWeeklyDistributionAttempts: Int = 6
    ) {
        self.dayAssignmentGenerator = dayAssignmentGenerator
        self.rnWeeklyDistributionValidator = rnWeeklyDistributionValidator
        self.maxRNWeeklyDistributionAttempts = max(1, maxRNWeeklyDistributionAttempts)
    }

    func generateScheduleBlock(
        startingAt startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        generateValidatedScheduleBlock({ attempt in
            if attempt == 0 {
                return generateChronologicalScheduleBlockStartingAt(
                    startDate,
                    dayCount: dayCount,
                    dailyConstraints: dailyConstraints,
                    staffPool: staffPool,
                    tieBreakSeed: attempt
                )
            }

            return dayAssignmentGenerator.generateScheduleBlockStartingAt(
                startDate,
                dayCount: dayCount,
                dailyConstraints: dailyConstraints,
                staffPool: attempt == 1 ? staffPool : rotatedStaffPool(staffPool, attempt: attempt),
                tieBreakSeed: attempt == 1 ? 0 : attempt
            )
        }, staffPool: staffPool)
    }

    func generateScheduleBlock(
        startingAt startDate: Date,
        weekCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        generateValidatedScheduleBlock({ attempt in
            if attempt == 0 {
                return generateChronologicalScheduleBlockStartingAt(
                    startDate,
                    weekCount: weekCount,
                    dailyConstraints: dailyConstraints,
                    staffPool: staffPool,
                    tieBreakSeed: attempt
                )
            }

            return dayAssignmentGenerator.generateScheduleBlockStartingAt(
                startDate,
                weekCount: weekCount,
                dailyConstraints: dailyConstraints,
                staffPool: attempt == 1 ? staffPool : rotatedStaffPool(staffPool, attempt: attempt),
                tieBreakSeed: attempt == 1 ? 0 : attempt
            )
        }, staffPool: staffPool)
    }

    func regenerateDaySchedule(
        in schedule: ScheduleBlock,
        on date: Date,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> DaySchedule? {
        dayAssignmentGenerator.regenerateDaySchedule(
            in: schedule,
            on: date,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )
    }

    func regenerateWeekSchedule(
        in schedule: ScheduleBlock,
        weekIndex: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> [DaySchedule]? {
        dayAssignmentGenerator.regenerateWeekSchedule(
            in: schedule,
            weekIndex: weekIndex,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )
    }

    func regenerateScheduleBlock(
        in schedule: ScheduleBlock,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ScheduleBlock {
        generateValidatedScheduleBlock({ attempt in
            dayAssignmentGenerator.regenerateScheduleBlock(
                in: schedule,
                dailyConstraints: dailyConstraints,
                staffPool: rotatedStaffPool(staffPool, attempt: attempt),
                tieBreakSeed: attempt
            )
        }, staffPool: staffPool)
    }

    private func generateValidatedScheduleBlock(
        _ generate: (Int) -> ScheduleBlock,
        staffPool: [Staff]
    ) -> ScheduleBlock {
        var latestSchedule = generate(0)

        guard rnWeeklyDistributionValidator.validate(schedule: latestSchedule, staffPool: staffPool).isAcceptable == false else {
            return latestSchedule
        }

        for attempt in 1..<maxRNWeeklyDistributionAttempts {
            latestSchedule = generate(attempt)

            if rnWeeklyDistributionValidator.validate(schedule: latestSchedule, staffPool: staffPool).isAcceptable {
                return latestSchedule
            }
        }

        return latestSchedule
    }

    private func generateChronologicalScheduleBlockStartingAt(
        _ startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        tieBreakSeed: Int
    ) -> ScheduleBlock {
        let normalizedStartDate = DateMath.startOfDay(startDate)
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: normalizedStartDate)
        let days = dayAssignmentGenerator.generateDaySchedulesStartingAt(
            normalizedStartDate,
            dayCount: dayCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            tieBreakSeed: tieBreakSeed,
            accumulator: &accumulator
        )

        let weeks = (dayCount + 6) / 7
        return ScheduleBlock(startDate: normalizedStartDate, weeks: weeks, days: days)
    }

    private func generateChronologicalScheduleBlockStartingAt(
        _ startDate: Date,
        weekCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        tieBreakSeed: Int
    ) -> ScheduleBlock {
        guard weekCount > 0 else {
            return ScheduleBlock(startDate: DateMath.startOfDay(startDate), weeks: 0, days: [])
        }

        return generateChronologicalScheduleBlockStartingAt(
            startDate,
            dayCount: weekCount * 7,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            tieBreakSeed: tieBreakSeed
        )
    }

    private func rotatedStaffPool(_ staffPool: [Staff], attempt: Int) -> [Staff] {
        guard staffPool.isEmpty == false else {
            return staffPool
        }

        let rotation = attempt % staffPool.count
        guard rotation > 0 else {
            return staffPool
        }

        return Array(staffPool[rotation...] + staffPool[..<rotation])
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

    func selectBestCandidate(
        from preferredStaffPool: [Staff],
        fallbackStaffPool: [Staff],
        shift: EligibilityShift,
        dayContext: EligibilityDayContext,
        scoringContext: CandidateScoringContext
    ) -> Staff? {
        if let preferredCandidate = selectBestCandidate(
            from: preferredStaffPool,
            shift: shift,
            dayContext: dayContext,
            scoringContext: scoringContext
        ) {
            return preferredCandidate
        }

        return selectBestCandidate(
            from: fallbackStaffPool,
            shift: shift,
            dayContext: dayContext,
            scoringContext: scoringContext
        )
    }

    func generateAssignmentsForDay(
        shifts: [EligibilityShift],
        date: Date,
        staffPool: [Staff],
        tieBreakSeed: Int = 0,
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
            let dayContext = accumulator.dayContext(for: normalizedDate)
            let scoringContext = accumulator.scoringContext(
                for: normalizedDate,
                tieBreakSeed: tieBreakSeed
            )
            let selectedStaff = selectBestCandidate(
                from: staffPool,
                shift: shift,
                dayContext: dayContext,
                scoringContext: scoringContext
            )

            let assignment: Assignment
            if let selectedStaff {
                assignment = Assignment(
                    role: shift.role,
                    position: shift.position,
                    slotType: shift.slotType,
                    staffId: selectedStaff.id,
                    staffName: selectedStaff.name
                )
            } else {
                assignment = .unfilled(
                    role: shift.role,
                    position: shift.position,
                    slotType: shift.slotType
                )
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
        tieBreakSeed: Int = 0,
        accumulator: inout ScheduleStateAccumulator
    ) -> DaySchedule {
        generateDayScheduleForDate(
            date: date,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            preservedAssignments: [],
            slotTemplatesByKey: [:],
            tieBreakSeed: tieBreakSeed,
            accumulator: &accumulator
        )
    }

    func regenerateDaySchedule(
        in schedule: ScheduleBlock,
        on date: Date,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> DaySchedule? {
        let normalizedDate = DateMath.startOfDay(date)
        guard let existingDay = schedule.days.first(where: { $0.date == normalizedDate }) else {
            return nil
        }

        var accumulator = ScheduleStateAccumulator(scheduleStartDate: schedule.startDate)
        let priorDays = schedule.days
            .filter { $0.date < normalizedDate }
            .sorted(by: { $0.date < $1.date })

        for day in priorDays {
            accumulator.absorb(daySchedule: day)
        }

        let preservedAssignments = sortAssignments(existingDay.assignments.filter(\.isLocked))
        let slotTemplatesByKey = Dictionary(
            uniqueKeysWithValues: existingDay.assignments.map { assignment in
                (slotKey(for: assignment), assignment)
            }
        )

        return generateDayScheduleForDate(
            date: normalizedDate,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            preservedAssignments: preservedAssignments,
            slotTemplatesByKey: slotTemplatesByKey,
            accumulator: &accumulator
        )
    }

    func regenerateWeekSchedule(
        in schedule: ScheduleBlock,
        weekIndex: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> [DaySchedule]? {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        let targetDays = sortedDays.filter { day in
            DateMath.weekIndex(
                for: day.date,
                relativeTo: schedule.startDate,
                weekStartsOn: ScheduleConstants.weekStartsOn
            ) == weekIndex
        }

        guard targetDays.isEmpty == false else {
            return nil
        }

        var accumulator = ScheduleStateAccumulator(scheduleStartDate: schedule.startDate)

        for day in sortedDays where day.date < targetDays[0].date {
            accumulator.absorb(daySchedule: day)
        }

        var regeneratedDays: [DaySchedule] = []
        regeneratedDays.reserveCapacity(targetDays.count)

        for existingDay in targetDays {
            let regeneratedDay = generateDayScheduleForDate(
                date: existingDay.date,
                dailyConstraints: dailyConstraints,
                staffPool: staffPool,
                preservedAssignments: preservedAssignments(from: existingDay),
                slotTemplatesByKey: slotTemplatesByKey(for: existingDay),
                accumulator: &accumulator
            )
            regeneratedDays.append(regeneratedDay)
        }

        return regeneratedDays
    }

    func regenerateScheduleBlock(
        in schedule: ScheduleBlock,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        tieBreakSeed: Int = 0
    ) -> ScheduleBlock {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: schedule.startDate)

        var regeneratedDays: [DaySchedule] = []
        regeneratedDays.reserveCapacity(sortedDays.count)

        for existingDay in sortedDays {
            let regeneratedDay = generateDayScheduleForDate(
                date: existingDay.date,
                dailyConstraints: dailyConstraints,
                staffPool: staffPool,
                preservedAssignments: preservedAssignments(from: existingDay),
                slotTemplatesByKey: slotTemplatesByKey(for: existingDay),
                tieBreakSeed: tieBreakSeed,
                accumulator: &accumulator
            )
            regeneratedDays.append(regeneratedDay)
        }

        let regeneratedSchedule = ScheduleBlock(
            startDate: schedule.startDate,
            weeks: schedule.weeks,
            days: regeneratedDays
        )

        return applyWeekendSmoothing(in: regeneratedSchedule, staffPool: staffPool)
    }

    func applyWeekendSmoothing(
        in schedule: ScheduleBlock,
        staffPool: [Staff]
    ) -> ScheduleBlock {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        guard sortedDays.isEmpty == false else {
            return schedule
        }

        let staffByID = Dictionary(uniqueKeysWithValues: staffPool.map { ($0.id, $0) })
        let pctStaffByID = Dictionary(
            uniqueKeysWithValues: staffPool
                .filter { $0.role == .pct }
                .map { ($0.id, $0) }
        )

        guard pctStaffByID.isEmpty == false else {
            return ScheduleBlock(
                startDate: schedule.startDate,
                weeks: schedule.weeks,
                days: sortedDays
            )
        }

        var workingSchedule = ScheduleBlock(
            startDate: schedule.startDate,
            weeks: schedule.weeks,
            days: sortedDays
        )

        for saturdayDate in sortedDays
            .filter({ $0.dayOfWeek == .saturday })
            .map(\.date)
        {
            guard let currentSaturdayDay = workingSchedule.days.first(where: { $0.date == saturdayDate }) else {
                continue
            }

            let saturdayWorkerIDs = orderedAssignments(for: currentSaturdayDay)
                .filter { $0.role == .pct && $0.isUnfilled == false && $0.isLocked == false }
                .map(\.staffId)
                .sorted()

            for staffID in saturdayWorkerIDs {
                guard pctStaffByID[staffID] != nil else {
                    continue
                }

                let snapshot = workingSchedule
                let preferredTargetDates = [
                    DateMath.addDays(1, to: saturdayDate),
                    DateMath.addDays(2, to: saturdayDate)
                ]

                if let smoothedSchedule = attemptWeekendSmoothing(
                    for: staffID,
                    targetDates: preferredTargetDates,
                    in: snapshot,
                    staffByID: staffByID
                ) {
                    workingSchedule = smoothedSchedule
                    continue
                }

                let fallbackTargetDates = [
                    saturdayDate,
                    DateMath.addDays(1, to: saturdayDate)
                ]

                if let smoothedSchedule = attemptWeekendSmoothing(
                    for: staffID,
                    targetDates: fallbackTargetDates,
                    in: snapshot,
                    staffByID: staffByID
                ) {
                    workingSchedule = smoothedSchedule
                }
            }
        }

        return workingSchedule
    }

    private func generateDayScheduleForDate(
        date: Date,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        preservedAssignments: [Assignment],
        slotTemplatesByKey: [AssignmentSlotKey: Assignment],
        tieBreakSeed: Int = 0,
        accumulator: inout ScheduleStateAccumulator
    ) -> DaySchedule {
        let normalizedDate = DateMath.startOfDay(date)
        let weekday = DateMath.jsWeekday(for: normalizedDate)
        let orderedPreservedAssignments = sortAssignments(preservedAssignments)

        for assignment in orderedPreservedAssignments {
            accumulator.recordAssignment(assignment, on: normalizedDate)
        }

        let shifts = dailyConstraints
            .first(where: { $0.weekday == weekday })
            .map { shiftsToFill(from: $0) } ?? []
        let preservedSlots = Set(orderedPreservedAssignments.map { slotKey(for: $0) })
        let unlockedShifts = shifts.filter { preservedSlots.contains(slotKey(for: $0)) == false }

        let regeneratedAssignments = generateAssignmentsForDay(
            shifts: unlockedShifts,
            date: normalizedDate,
            staffPool: staffPool,
            tieBreakSeed: tieBreakSeed,
            accumulator: &accumulator
        )
        .map { applySlotTemplateIfNeeded(to: $0, slotTemplatesByKey: slotTemplatesByKey) }

        let assignments = sortAssignments(
            orderedPreservedAssignments + regeneratedAssignments
        )
        let isClosed = shifts.isEmpty && assignments.isEmpty

        return DaySchedule(
            date: normalizedDate,
            dayOfWeek: weekday,
            isClosed: isClosed,
            assignments: assignments
        )
    }

    private func preservedAssignments(from day: DaySchedule) -> [Assignment] {
        sortAssignments(day.assignments.filter(\.isLocked))
    }

    private func slotTemplatesByKey(for day: DaySchedule) -> [AssignmentSlotKey: Assignment] {
        Dictionary(
            uniqueKeysWithValues: day.assignments.map { assignment in
                (slotKey(for: assignment), assignment)
            }
        )
    }

    private func requestedStaff(in staffPool: [Staff], on date: Date) -> [Staff] {
        staffPool.filter { $0.hasRequestedDay(on: date) }
    }

    func generateDaySchedulesStartingAt(
        _ startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        tieBreakSeed: Int = 0,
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
                tieBreakSeed: tieBreakSeed,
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
        staffPool: [Staff],
        tieBreakSeed: Int = 0
    ) -> ScheduleBlock {
        let normalizedStartDate = DateMath.startOfDay(startDate)
        guard dayCount > 0 else {
            return ScheduleBlock(startDate: normalizedStartDate, weeks: 0, days: [])
        }

        let initialSchedule = generateScheduleBlock(
            startingAt: normalizedStartDate,
            dayCount: dayCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            tieBreakSeed: tieBreakSeed,
            ordering: .saturdayFirst
        )

        let selectedSchedule: ScheduleBlock
        if containsUnderTargetPCTs(in: initialSchedule, staffPool: staffPool) {
            let balancedSchedule = generateScheduleBlock(
                startingAt: normalizedStartDate,
                dayCount: dayCount,
                dailyConstraints: dailyConstraints,
                staffPool: staffPool,
                tieBreakSeed: tieBreakSeed + 1,
                ordering: .saturdayFirst
            )

            selectedSchedule = pctShortfall(in: balancedSchedule, staffPool: staffPool) < pctShortfall(
                in: initialSchedule,
                staffPool: staffPool
            ) ? balancedSchedule : initialSchedule
        } else {
            selectedSchedule = initialSchedule
        }

        return applyWeekendSmoothing(in: selectedSchedule, staffPool: staffPool)
    }

    func generateScheduleBlockStartingAt(
        _ startDate: Date,
        weekCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        tieBreakSeed: Int = 0
    ) -> ScheduleBlock {
        guard weekCount > 0 else {
            return ScheduleBlock(startDate: startDate, weeks: 0, days: [])
        }

        let dayCount = weekCount * 7
        var block = generateScheduleBlockStartingAt(
            startDate,
            dayCount: dayCount,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool,
            tieBreakSeed: tieBreakSeed
        )
        block.weeks = weekCount
        return block
    }

    private func generateScheduleBlock(
        startingAt startDate: Date,
        dayCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff],
        tieBreakSeed: Int,
        ordering: ScheduleGenerationOrdering
    ) -> ScheduleBlock {
        let normalizedStartDate = DateMath.startOfDay(startDate)
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: normalizedStartDate)
        let orderedDates = orderedDates(
            startingAt: normalizedStartDate,
            dayCount: dayCount,
            ordering: ordering
        )
        var assignmentsByDate: [Date: [Assignment]] = [:]

        for slotTypePass in [false, true] {
            for date in orderedDates {
                let weekday = DateMath.jsWeekday(for: date)
                let shifts = dailyConstraints
                    .first(where: { $0.weekday == weekday })
                    .map { shiftsToFill(from: $0) } ?? []
                let shiftsForPass = shifts.filter { shift in
                    slotTypePass ? shift.slotType == .standard : shift.slotType != .standard
                }

                guard shiftsForPass.isEmpty == false else {
                    continue
                }

                assignmentsByDate[date, default: []].append(
                    contentsOf: generateAssignmentsForDay(
                        shifts: shiftsForPass,
                        date: date,
                        staffPool: staffPool,
                        tieBreakSeed: tieBreakSeed,
                        accumulator: &accumulator
                    )
                )
            }
        }

        let days = orderedDates.map { date in
            let weekday = DateMath.jsWeekday(for: date)
            let shifts = dailyConstraints
                .first(where: { $0.weekday == weekday })
                .map { shiftsToFill(from: $0) } ?? []
            let assignments = sortAssignments(assignmentsByDate[date, default: []])

            return DaySchedule(
                date: date,
                dayOfWeek: weekday,
                isClosed: shifts.isEmpty && assignments.isEmpty,
                assignments: assignments
            )
        }
        .sorted(by: { $0.date < $1.date })

        let weeks = (dayCount + 6) / 7
        return ScheduleBlock(startDate: normalizedStartDate, weeks: weeks, days: days)
    }

    private func orderedDates(
        startingAt startDate: Date,
        dayCount: Int,
        ordering: ScheduleGenerationOrdering
    ) -> [Date] {
        let normalizedStartDate = DateMath.startOfDay(startDate)
        let dates = (0..<dayCount).map { offset in
            DateMath.addDays(offset, to: normalizedStartDate)
        }

        switch ordering {
        case .chronological:
            return dates
        case .saturdayFirst:
            return dates.sorted { lhs, rhs in
                let lhsIsSaturday = DateMath.jsWeekday(for: lhs) == .saturday
                let rhsIsSaturday = DateMath.jsWeekday(for: rhs) == .saturday

                if lhsIsSaturday != rhsIsSaturday {
                    return lhsIsSaturday && !rhsIsSaturday
                }

                return lhs < rhs
            }
        }
    }

    private func containsUnderTargetPCTs(
        in schedule: ScheduleBlock,
        staffPool: [Staff]
    ) -> Bool {
        pctShortfall(in: schedule, staffPool: staffPool) > 0
    }

    private func pctShortfall(in schedule: ScheduleBlock, staffPool: [Staff]) -> Int {
        let pctStaff = staffPool.filter { $0.role == .pct }
        guard pctStaff.isEmpty == false else {
            return 0
        }

        var runningStats = RunningScheduleStats()

        for daySchedule in schedule.days {
            let weekIndex = DateMath.weekIndex(
                for: daySchedule.date,
                relativeTo: schedule.startDate,
                weekStartsOn: ScheduleConstants.weekStartsOn
            )

            for assignment in daySchedule.assignments {
                guard assignment.isUnfilled == false else {
                    continue
                }

                runningStats.recordAssignment(
                    staffID: assignment.staffId,
                    date: daySchedule.date,
                    weekday: daySchedule.dayOfWeek,
                    weekIndex: weekIndex
                )
            }
        }

        return pctStaff.reduce(0) { total, staff in
            let weeklyTarget = staff.preferences.weeklyTarget(for: .pct)

            let shortfall = (0..<max(0, schedule.weeks)).reduce(0) { subtotal, weekIndex in
                let weeklyCount = runningStats.shifts(for: staff.id, weekIndex: weekIndex)
                return subtotal + max(0, weeklyTarget - weeklyCount)
            }

            return total + shortfall
        }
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
                        position: position,
                        slotType: .generatedSlotType(for: constraint.weekday, position: position)
                    )
                )
            }
        }

        return shifts
    }

    private func slotKey(for assignment: Assignment) -> AssignmentSlotKey {
        AssignmentSlotKey(role: assignment.role, position: assignment.position)
    }

    private func slotKey(for shift: EligibilityShift) -> AssignmentSlotKey {
        AssignmentSlotKey(role: shift.role, position: shift.position)
    }

    private func applySlotTemplateIfNeeded(
        to assignment: Assignment,
        slotTemplatesByKey: [AssignmentSlotKey: Assignment]
    ) -> Assignment {
        guard let template = slotTemplatesByKey[slotKey(for: assignment)] else {
            return assignment
        }

        var updatedAssignment = assignment
        updatedAssignment.slotType = template.slotType

        if updatedAssignment.hours == nil, let hours = template.hours {
            updatedAssignment.hours = hours
        }

        return updatedAssignment
    }

    private func attemptWeekendSmoothing(
        for staffID: String,
        targetDates: [Date],
        in schedule: ScheduleBlock,
        staffByID: [String: Staff]
    ) -> ScheduleBlock? {
        let normalizedTargetDates = targetDates.map(DateMath.startOfDay)

        guard let sourceReference = firstWeekendAssignmentReference(
            for: staffID,
            targetDates: normalizedTargetDates,
            in: schedule
        ) else {
            return schedule
        }

        let candidates = weekendSwapCandidates(
            sourceReference: sourceReference,
            targetDates: Set(normalizedTargetDates),
            in: schedule
        )

        guard candidates.isEmpty == false else {
            return nil
        }

        for candidate in candidates {
            let swappedSchedule = swapStaff(
                in: schedule,
                sourceReference: sourceReference,
                donorReference: candidate.reference
            )

            guard isValidSchedule(swappedSchedule, staffByID: staffByID) else {
                continue
            }

            if let resolvedSchedule = attemptWeekendSmoothing(
                for: staffID,
                targetDates: normalizedTargetDates,
                in: swappedSchedule,
                staffByID: staffByID
            ) {
                return resolvedSchedule
            }
        }

        return nil
    }

    private func weekendSwapCandidates(
        sourceReference: WeekendAssignmentReference,
        targetDates: Set<Date>,
        in schedule: ScheduleBlock
    ) -> [WeekendSwapCandidate] {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        guard
            sortedDays.indices.contains(sourceReference.dayIndex),
            orderedAssignments(for: sortedDays[sourceReference.dayIndex]).indices.contains(sourceReference.assignmentIndex)
        else {
            return []
        }

        let sourceDay = sortedDays[sourceReference.dayIndex]
        let sourceAssignment = orderedAssignments(for: sourceDay)[sourceReference.assignmentIndex]

        var candidates: [WeekendSwapCandidate] = []

        for (dayIndex, day) in sortedDays.enumerated() {
            guard
                day.date > sourceDay.date,
                targetDates.contains(DateMath.startOfDay(day.date)) == false
            else {
                continue
            }

            for (assignmentIndex, assignment) in orderedAssignments(for: day).enumerated() {
                guard assignment.isUnfilled == false, assignment.isLocked == false else {
                    continue
                }

                guard assignment.role == sourceAssignment.role else {
                    continue
                }

                guard assignment.slotType == sourceAssignment.slotType else {
                    continue
                }

                guard assignment.staffId != sourceAssignment.staffId else {
                    continue
                }

                let donorReference = WeekendAssignmentReference(
                    dayIndex: dayIndex,
                    assignmentIndex: assignmentIndex
                )

                candidates.append(
                    WeekendSwapCandidate(
                        reference: donorReference,
                        breaksBlock: donorSwapBreaksBlock(
                            staffID: assignment.staffId,
                            on: day.date,
                            in: schedule
                        )
                    )
                )
            }
        }

        return candidates.sorted { lhs, rhs in
            if lhs.breaksBlock != rhs.breaksBlock {
                return lhs.breaksBlock == false && rhs.breaksBlock == true
            }

            let lhsDay = sortedDays[lhs.reference.dayIndex]
            let rhsDay = sortedDays[rhs.reference.dayIndex]

            if lhsDay.date != rhsDay.date {
                return lhsDay.date < rhsDay.date
            }

            let lhsAssignment = orderedAssignments(for: lhsDay)[lhs.reference.assignmentIndex]
            let rhsAssignment = orderedAssignments(for: rhsDay)[rhs.reference.assignmentIndex]

            if lhsAssignment.position != rhsAssignment.position {
                return lhsAssignment.position < rhsAssignment.position
            }

            return lhsAssignment.staffId < rhsAssignment.staffId
        }
    }

    private func hasAssignment(
        staffID: String,
        on date: Date,
        in schedule: ScheduleBlock
    ) -> Bool {
        let normalizedDate = DateMath.startOfDay(date)
        guard let day = schedule.days.first(where: { $0.date == normalizedDate }) else {
            return false
        }

        return orderedAssignments(for: day).contains { assignment in
            assignment.isUnfilled == false && assignment.staffId == staffID
        }
    }

    private func donorSwapBreaksBlock(
        staffID: String,
        on donorDate: Date,
        in schedule: ScheduleBlock
    ) -> Bool {
        let previousDate = DateMath.addDays(-1, to: donorDate)
        let nextDate = DateMath.addDays(1, to: donorDate)

        return hasAssignment(staffID: staffID, on: previousDate, in: schedule)
            && hasAssignment(staffID: staffID, on: nextDate, in: schedule)
    }

    private func firstWeekendAssignmentReference(
        for staffID: String,
        targetDates: [Date],
        in schedule: ScheduleBlock
    ) -> WeekendAssignmentReference? {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })

        for (dayIndex, day) in sortedDays.enumerated() {
            guard targetDates.contains(DateMath.startOfDay(day.date)) else {
                continue
            }

            let assignments = orderedAssignments(for: day)
            for (assignmentIndex, assignment) in assignments.enumerated() {
                guard assignment.isUnfilled == false, assignment.staffId == staffID else {
                    continue
                }

                return WeekendAssignmentReference(
                    dayIndex: dayIndex,
                    assignmentIndex: assignmentIndex
                )
            }
        }

        return nil
    }

    private func swapStaff(
        in schedule: ScheduleBlock,
        sourceReference: WeekendAssignmentReference,
        donorReference: WeekendAssignmentReference
    ) -> ScheduleBlock {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        guard
            sortedDays.indices.contains(sourceReference.dayIndex),
            sortedDays.indices.contains(donorReference.dayIndex)
        else {
            return schedule
        }

        var updatedDays = sortedDays
        var sourceDayAssignments = orderedAssignments(for: updatedDays[sourceReference.dayIndex])
        var donorDayAssignments = orderedAssignments(for: updatedDays[donorReference.dayIndex])

        guard
            sourceDayAssignments.indices.contains(sourceReference.assignmentIndex),
            donorDayAssignments.indices.contains(donorReference.assignmentIndex)
        else {
            return schedule
        }

        let sourceAssignment = sourceDayAssignments[sourceReference.assignmentIndex]
        let donorAssignment = donorDayAssignments[donorReference.assignmentIndex]

        sourceDayAssignments[sourceReference.assignmentIndex].staffId = donorAssignment.staffId
        sourceDayAssignments[sourceReference.assignmentIndex].staffName = donorAssignment.staffName

        donorDayAssignments[donorReference.assignmentIndex].staffId = sourceAssignment.staffId
        donorDayAssignments[donorReference.assignmentIndex].staffName = sourceAssignment.staffName

        updatedDays[sourceReference.dayIndex] = DaySchedule(
            date: updatedDays[sourceReference.dayIndex].date,
            dayOfWeek: updatedDays[sourceReference.dayIndex].dayOfWeek,
            isClosed: updatedDays[sourceReference.dayIndex].isClosed,
            assignments: sourceDayAssignments
        )
        updatedDays[donorReference.dayIndex] = DaySchedule(
            date: updatedDays[donorReference.dayIndex].date,
            dayOfWeek: updatedDays[donorReference.dayIndex].dayOfWeek,
            isClosed: updatedDays[donorReference.dayIndex].isClosed,
            assignments: donorDayAssignments
        )

        return ScheduleBlock(
            startDate: schedule.startDate,
            weeks: schedule.weeks,
            days: updatedDays
        )
    }

    private func isValidSchedule(
        _ schedule: ScheduleBlock,
        staffByID: [String: Staff]
    ) -> Bool {
        var accumulator = ScheduleStateAccumulator(scheduleStartDate: schedule.startDate)

        for day in schedule.days.sorted(by: { $0.date < $1.date }) {
            for assignment in orderedAssignments(for: day) {
                guard assignment.isUnfilled == false else {
                    continue
                }

                guard let staff = staffByID[assignment.staffId] else {
                    return false
                }

                let shift = EligibilityShift(
                    role: assignment.role,
                    position: assignment.position,
                    slotType: assignment.slotType,
                    isLockedAssignment: assignment.isLocked
                )

                let validation = eligibilityKernel.evaluate(
                    staff: staff,
                    shift: shift,
                    dayContext: accumulator.dayContext(for: day.date)
                )

                guard validation.isEligible else {
                    return false
                }

                accumulator.recordAssignment(assignment, on: day.date)
            }
        }

        return true
    }

    private func orderedAssignments(for day: DaySchedule) -> [Assignment] {
        day.assignments.sorted { lhs, rhs in
            if lhs.position != rhs.position {
                return lhs.position < rhs.position
            }

            if lhs.slotType != rhs.slotType {
                return lhs.slotType.rawValue < rhs.slotType.rawValue
            }

            return lhs.role.rawValue < rhs.role.rawValue
        }
    }

    private func sortAssignments(_ assignments: [Assignment]) -> [Assignment] {
        assignments.sorted { lhs, rhs in
            if lhs.position != rhs.position {
                return lhs.position < rhs.position
            }

            return lhs.role.rawValue < rhs.role.rawValue
        }
    }
}
