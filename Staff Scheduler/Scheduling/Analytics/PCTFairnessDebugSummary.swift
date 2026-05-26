import Foundation

struct PCTFairnessDebugSummary: Equatable, Sendable {
    var weeks: [PCTFairnessDebugWeekSummary]

    var debugDescription: String {
        guard weeks.isEmpty == false else {
            return "PCT fairness summary: no weeks"
        }

        return weeks.map(\.debugDescription).joined(separator: "\n")
    }
}

struct PCTFairnessDebugWeekSummary: Equatable, Sendable {
    var weekIndex: Int
    var startDate: Date
    var endDate: Date
    var totalShiftsByPCT: [PCTFairnessDebugStaffCount]
    var openerCountsByPCT: [PCTFairnessDebugStaffCount]
    var closerCountsByPCT: [PCTFairnessDebugStaffCount]
    var closeOpenWarnings: [PCTFairnessDebugCloseOpenWarning]
    var repeatedAssignments: [PCTFairnessDebugRepeatedAssignment]
    var staffAtWeeklyCap: [PCTFairnessDebugStaffCap]
    var unfilledPrioritySlots: [PCTFairnessDebugUnfilledSlot]

    var debugDescription: String {
        let range = "\(DateMath.formatISODate(startDate))...\(DateMath.formatISODate(endDate))"
        return [
            "week \(weekIndex) \(range)",
            "  total shifts: \(PCTFairnessDebugFormatter.staffCounts(totalShiftsByPCT))",
            "  openers: \(PCTFairnessDebugFormatter.staffCounts(openerCountsByPCT))",
            "  closers: \(PCTFairnessDebugFormatter.staffCounts(closerCountsByPCT))",
            "  close->open: \(PCTFairnessDebugFormatter.closeOpenWarnings(closeOpenWarnings))",
            "  repeats: \(PCTFairnessDebugFormatter.repeatedAssignments(repeatedAssignments))",
            "  weekly cap: \(PCTFairnessDebugFormatter.staffCaps(staffAtWeeklyCap))",
            "  unfilled priority: \(PCTFairnessDebugFormatter.unfilledSlots(unfilledPrioritySlots))"
        ].joined(separator: "\n")
    }
}

struct PCTFairnessDebugStaffCount: Equatable, Sendable {
    var staffID: String
    var staffName: String
    var count: Int
}

struct PCTFairnessDebugStaffCap: Equatable, Sendable {
    var staffID: String
    var staffName: String
    var count: Int
    var cap: Int
}

struct PCTFairnessDebugCloseOpenWarning: Equatable, Sendable {
    var staffID: String
    var staffName: String
    var closeDate: Date
    var openDate: Date
}

struct PCTFairnessDebugRepeatedAssignment: Equatable, Sendable {
    var staffID: String
    var staffName: String
    var weekday: Weekday
    var slotType: ShiftSlotType
    var weeks: [Int]
}

struct PCTFairnessDebugUnfilledSlot: Equatable, Sendable {
    var date: Date
    var weekday: Weekday
    var slotType: ShiftSlotType
    var position: Int
}

struct PCTFairnessDebugSummaryBuilder {
    func summarize(
        scheduleBlock: ScheduleBlock,
        staffPool: [Staff],
        weekStartsOn: Weekday = ScheduleConstants.weekStartsOn
    ) -> PCTFairnessDebugSummary {
        let pctStaff = pctMetadataByStaffID(scheduleBlock: scheduleBlock, staffPool: staffPool)
        let sortedStaffIDs = pctStaff.keys.sorted { lhs, rhs in
            sortedBefore(lhs: lhs, rhs: rhs, metadata: pctStaff)
        }
        let sortedDays = scheduleBlock.days.sorted { $0.date < $1.date }
        let weekCount = max(0, scheduleBlock.weeks)
        let patternWeeks = patternWeeksByStaff(scheduleBlock: scheduleBlock, pctStaff: pctStaff, weekStartsOn: weekStartsOn)

        let weeks = (0..<weekCount).map { weekIndex in
            weekSummary(
                weekIndex: weekIndex,
                scheduleBlock: scheduleBlock,
                sortedDays: sortedDays,
                pctStaff: pctStaff,
                sortedStaffIDs: sortedStaffIDs,
                patternWeeks: patternWeeks,
                weekStartsOn: weekStartsOn
            )
        }

        return PCTFairnessDebugSummary(weeks: weeks)
    }

    private func weekSummary(
        weekIndex: Int,
        scheduleBlock: ScheduleBlock,
        sortedDays: [DaySchedule],
        pctStaff: [String: Staff],
        sortedStaffIDs: [String],
        patternWeeks: [String: [PCTFairnessDebugPatternKey: Set<Int>]],
        weekStartsOn: Weekday
    ) -> PCTFairnessDebugWeekSummary {
        let weekStart = DateMath.addDays(weekIndex * 7, to: DateMath.startOfWeek(for: scheduleBlock.startDate, weekStartsOn: weekStartsOn))
        let weekEnd = DateMath.addDays(6, to: weekStart)
        var totalCounts: [String: Int] = [:]
        var openerCounts: [String: Int] = [:]
        var closerCounts: [String: Int] = [:]
        var closeOpenWarnings: [PCTFairnessDebugCloseOpenWarning] = []
        var repeatedAssignmentsByKey: [PCTFairnessDebugRepeatKey: Set<Int>] = [:]
        var unfilledPrioritySlots: [PCTFairnessDebugUnfilledSlot] = []
        var closerStaffByDate: [Date: Set<String>] = [:]
        var openerStaffByDate: [Date: Set<String>] = [:]

        for day in sortedDays where DateMath.weekIndex(for: day.date, relativeTo: scheduleBlock.startDate, weekStartsOn: weekStartsOn) == weekIndex {
            for assignment in day.assignments where assignment.role == .pct {
                if assignment.isUnfilled {
                    if assignment.slotType == .opener || assignment.slotType == .closer {
                        unfilledPrioritySlots.append(PCTFairnessDebugUnfilledSlot(
                            date: day.date,
                            weekday: day.dayOfWeek,
                            slotType: assignment.slotType,
                            position: assignment.position
                        ))
                    }
                    continue
                }

                guard pctStaff[assignment.staffId] != nil else {
                    continue
                }

                totalCounts[assignment.staffId, default: 0] += 1

                if assignment.slotType == .opener {
                    openerCounts[assignment.staffId, default: 0] += 1
                    openerStaffByDate[day.date, default: []].insert(assignment.staffId)
                } else if assignment.slotType == .closer {
                    closerCounts[assignment.staffId, default: 0] += 1
                    closerStaffByDate[day.date, default: []].insert(assignment.staffId)
                }

                let patternKey = PCTFairnessDebugPatternKey(weekday: day.dayOfWeek, slotType: assignment.slotType)
                let weeksForPattern = patternWeeks[assignment.staffId]?[patternKey, default: []] ?? []
                if weeksForPattern.count > 1 {
                    let repeatKey = PCTFairnessDebugRepeatKey(
                        staffID: assignment.staffId,
                        weekday: day.dayOfWeek,
                        slotType: assignment.slotType
                    )
                    repeatedAssignmentsByKey[repeatKey, default: []].formUnion(weeksForPattern)
                }
            }
        }

        for (closeDate, closerStaffIDs) in closerStaffByDate {
            let nextDate = DateMath.addDays(1, to: closeDate)
            let nextOpeners = openerStaffByDate[nextDate, default: []]
            for staffID in closerStaffIDs.intersection(nextOpeners) {
                if let staff = pctStaff[staffID] {
                    closeOpenWarnings.append(PCTFairnessDebugCloseOpenWarning(
                        staffID: staffID,
                        staffName: staff.name,
                        closeDate: closeDate,
                        openDate: nextDate
                    ))
                }
            }
        }

        let staffAtWeeklyCap = sortedStaffIDs.compactMap { staffID -> PCTFairnessDebugStaffCap? in
            guard let staff = pctStaff[staffID], let cap = staff.preferences.weeklyHardCap(for: .pct) else {
                return nil
            }

            let count = totalCounts[staffID, default: 0]
            guard count >= cap else {
                return nil
            }

            return PCTFairnessDebugStaffCap(staffID: staffID, staffName: staff.name, count: count, cap: cap)
        }

        return PCTFairnessDebugWeekSummary(
            weekIndex: weekIndex,
            startDate: weekStart,
            endDate: weekEnd,
            totalShiftsByPCT: staffCounts(from: totalCounts, sortedStaffIDs: sortedStaffIDs, metadata: pctStaff),
            openerCountsByPCT: staffCounts(from: openerCounts, sortedStaffIDs: sortedStaffIDs, metadata: pctStaff),
            closerCountsByPCT: staffCounts(from: closerCounts, sortedStaffIDs: sortedStaffIDs, metadata: pctStaff),
            closeOpenWarnings: closeOpenWarnings.sorted(by: sortCloseOpenWarning),
            repeatedAssignments: repeatedAssignments(from: repeatedAssignmentsByKey, metadata: pctStaff),
            staffAtWeeklyCap: staffAtWeeklyCap,
            unfilledPrioritySlots: unfilledPrioritySlots.sorted(by: sortUnfilledSlot)
        )
    }

    private func pctMetadataByStaffID(scheduleBlock: ScheduleBlock, staffPool: [Staff]) -> [String: Staff] {
        var metadata: [String: Staff] = [:]

        for staff in staffPool where staff.role == .pct {
            metadata[staff.id] = staff
        }

        for day in scheduleBlock.days {
            for assignment in day.assignments where assignment.role == .pct && assignment.isUnfilled == false {
                if metadata[assignment.staffId] == nil {
                    metadata[assignment.staffId] = Staff(
                        id: assignment.staffId,
                        name: assignment.staffName,
                        role: .pct
                    )
                }
            }
        }

        return metadata
    }

    private func patternWeeksByStaff(
        scheduleBlock: ScheduleBlock,
        pctStaff: [String: Staff],
        weekStartsOn: Weekday
    ) -> [String: [PCTFairnessDebugPatternKey: Set<Int>]] {
        var patternWeeks: [String: [PCTFairnessDebugPatternKey: Set<Int>]] = [:]

        for day in scheduleBlock.days {
            let weekIndex = DateMath.weekIndex(for: day.date, relativeTo: scheduleBlock.startDate, weekStartsOn: weekStartsOn)
            for assignment in day.assignments where assignment.role == .pct && assignment.isUnfilled == false && pctStaff[assignment.staffId] != nil {
                let patternKey = PCTFairnessDebugPatternKey(weekday: day.dayOfWeek, slotType: assignment.slotType)
                patternWeeks[assignment.staffId, default: [:]][patternKey, default: []].insert(weekIndex)
            }
        }

        return patternWeeks
    }

    private func staffCounts(
        from counts: [String: Int],
        sortedStaffIDs: [String],
        metadata: [String: Staff]
    ) -> [PCTFairnessDebugStaffCount] {
        sortedStaffIDs.compactMap { staffID in
            guard let staff = metadata[staffID] else {
                return nil
            }

            return PCTFairnessDebugStaffCount(
                staffID: staffID,
                staffName: staff.name,
                count: counts[staffID, default: 0]
            )
        }
    }

    private func repeatedAssignments(
        from repeatedAssignmentsByKey: [PCTFairnessDebugRepeatKey: Set<Int>],
        metadata: [String: Staff]
    ) -> [PCTFairnessDebugRepeatedAssignment] {
        repeatedAssignmentsByKey.compactMap { key, weeks -> PCTFairnessDebugRepeatedAssignment? in
            guard let staff = metadata[key.staffID] else {
                return nil
            }

            return PCTFairnessDebugRepeatedAssignment(
                staffID: key.staffID,
                staffName: staff.name,
                weekday: key.weekday,
                slotType: key.slotType,
                weeks: weeks.sorted()
            )
        }
        .sorted(by: sortRepeatedAssignment)
    }

    private func sortedBefore(lhs: String, rhs: String, metadata: [String: Staff]) -> Bool {
        guard let lhsStaff = metadata[lhs], let rhsStaff = metadata[rhs] else {
            return lhs < rhs
        }

        if lhsStaff.name != rhsStaff.name {
            return lhsStaff.name < rhsStaff.name
        }

        return lhs < rhs
    }

    private func sortCloseOpenWarning(_ lhs: PCTFairnessDebugCloseOpenWarning, _ rhs: PCTFairnessDebugCloseOpenWarning) -> Bool {
        if lhs.openDate != rhs.openDate {
            return lhs.openDate < rhs.openDate
        }

        if lhs.staffName != rhs.staffName {
            return lhs.staffName < rhs.staffName
        }

        return lhs.staffID < rhs.staffID
    }

    private func sortRepeatedAssignment(_ lhs: PCTFairnessDebugRepeatedAssignment, _ rhs: PCTFairnessDebugRepeatedAssignment) -> Bool {
        if lhs.staffName != rhs.staffName {
            return lhs.staffName < rhs.staffName
        }

        if lhs.staffID != rhs.staffID {
            return lhs.staffID < rhs.staffID
        }

        if lhs.weekday != rhs.weekday {
            return lhs.weekday.rawValue < rhs.weekday.rawValue
        }

        return lhs.slotType.rawValue < rhs.slotType.rawValue
    }

    private func sortUnfilledSlot(_ lhs: PCTFairnessDebugUnfilledSlot, _ rhs: PCTFairnessDebugUnfilledSlot) -> Bool {
        if lhs.date != rhs.date {
            return lhs.date < rhs.date
        }

        if lhs.position != rhs.position {
            return lhs.position < rhs.position
        }

        return lhs.slotType.rawValue < rhs.slotType.rawValue
    }
}

private struct PCTFairnessDebugPatternKey: Hashable {
    var weekday: Weekday
    var slotType: ShiftSlotType
}

private struct PCTFairnessDebugRepeatKey: Hashable {
    var staffID: String
    var weekday: Weekday
    var slotType: ShiftSlotType
}

private enum PCTFairnessDebugFormatter {
    static func staffCounts(_ counts: [PCTFairnessDebugStaffCount]) -> String {
        guard counts.isEmpty == false else {
            return "none"
        }

        return counts.map { "\($0.staffName)=\($0.count)" }.joined(separator: ", ")
    }

    static func closeOpenWarnings(_ warnings: [PCTFairnessDebugCloseOpenWarning]) -> String {
        guard warnings.isEmpty == false else {
            return "none"
        }

        return warnings.map {
            "\($0.staffName) \(DateMath.formatISODate($0.closeDate))->\(DateMath.formatISODate($0.openDate))"
        }.joined(separator: ", ")
    }

    static func repeatedAssignments(_ assignments: [PCTFairnessDebugRepeatedAssignment]) -> String {
        guard assignments.isEmpty == false else {
            return "none"
        }

        return assignments.map {
            "\($0.staffName) \($0.weekday.shortName) \($0.slotType.rawValue) weeks[\($0.weeks.map(String.init).joined(separator: ","))]"
        }.joined(separator: ", ")
    }

    static func staffCaps(_ caps: [PCTFairnessDebugStaffCap]) -> String {
        guard caps.isEmpty == false else {
            return "none"
        }

        return caps.map { "\($0.staffName)=\($0.count)/\($0.cap)" }.joined(separator: ", ")
    }

    static func unfilledSlots(_ slots: [PCTFairnessDebugUnfilledSlot]) -> String {
        guard slots.isEmpty == false else {
            return "none"
        }

        return slots.map {
            "\(DateMath.formatISODate($0.date)) \($0.weekday.shortName) \($0.slotType.rawValue)#\($0.position)"
        }.joined(separator: ", ")
    }
}
