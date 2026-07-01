import Foundation

enum WorkspaceStateEditError: LocalizedError, Equatable, Sendable {
    case noActiveSchedule
    case staffNotFound(id: String)
    case roleMismatch(expected: Role, actual: Role)
    case assignmentRoleMismatch(expected: Role, actual: Role)
    case assignmentViolatesEligibility(dateISO: String, role: Role, position: Int, reason: RuleViolationReason)
    case scheduleDayNotFound(dateISO: String)
    case scheduleWeekNotFound(weekIndex: Int)
    case assignmentSlotNotFound(dateISO: String, role: Role, position: Int)
    case assignmentSlotLocked(dateISO: String, role: Role, position: Int)
    case assignmentSourceUnfilled(dateISO: String, role: Role, position: Int)
    case assignmentDestinationFilled(dateISO: String, role: Role, position: Int)

    var errorDescription: String? {
        switch self {
        case .noActiveSchedule:
            return "No active schedule is available to edit."
        case .staffNotFound(let id):
            return "Could not find a staff member for id \(id)."
        case .roleMismatch(let expected, let actual):
            return "Expected a \(expected.rawValue) assignment but found staff with role \(actual.rawValue)."
        case .assignmentRoleMismatch(let expected, let actual):
            return "Expected a \(expected.rawValue) assignment but found a \(actual.rawValue) assignment."
        case .assignmentViolatesEligibility(let dateISO, let role, let position, let reason):
            return "\(role.rawValue) slot \(position + 1) on \(dateISO) cannot be moved there because \(reason.userFacingDescription)."
        case .scheduleDayNotFound(let dateISO):
            return "Could not find a schedule day for \(dateISO)."
        case .scheduleWeekNotFound(let weekIndex):
            return "Could not find schedule week \(weekIndex + 1)."
        case .assignmentSlotNotFound(let dateISO, let role, let position):
            return "Could not find \(role.rawValue) slot \(position + 1) on \(dateISO)."
        case .assignmentSlotLocked(let dateISO, let role, let position):
            return "\(role.rawValue) slot \(position + 1) on \(dateISO) is locked."
        case .assignmentSourceUnfilled(let dateISO, let role, let position):
            return "\(role.rawValue) slot \(position + 1) on \(dateISO) is already unfilled."
        case .assignmentDestinationFilled(let dateISO, let role, let position):
            return "\(role.rawValue) slot \(position + 1) on \(dateISO) must be empty for reassignment."
        }
    }
}

private extension RuleViolationReason {
    var userFacingDescription: String {
        switch self {
        case .invalidLockAssignment:
            return "that slot cannot be locked"
        case .roleMismatch:
            return "the source and destination roles do not match"
        case .missingOpenerQualification:
            return "the staff member cannot work opener shifts"
        case .missingCloserQualification:
            return "the staff member cannot work closer shifts"
        case .alreadyAssignedSameDay:
            return "the staff member is already assigned that day"
        case .rnWeeklyHardCapReached:
            return "the RN weekly hard cap has been reached"
        case .pctWeeklyHardCapReached:
            return "the PCT weekly hard cap has been reached"
        case .ptoBlocked:
            return "the staff member is unavailable on that date"
        case .blockedWeekday:
            return "the staff member is blocked on that weekday"
        }
    }
}

struct ScheduleSlotReference: Equatable, Sendable {
    let date: Date
    let role: Role
    let position: Int

    init(date: Date, role: Role, position: Int) {
        self.date = DateMath.startOfDay(date)
        self.role = role
        self.position = position
    }

    var dateISO: String {
        DateMath.formatISODate(date)
    }
}

enum ActiveScheduleSource: String, Codable, Equatable, Sendable {
    case generated
    case manual
}

struct WorkspaceSchema: Codable, Equatable, Sendable {
    var version: Int

    static let current = WorkspaceSchema(version: 1)

    func migratedToCurrent() throws -> WorkspaceSchema {
        switch version {
        case ...0:
            throw WorkspaceSchemaError.unsupportedVersion(version)
        case 1:
            return .current
        default:
            throw WorkspaceSchemaError.unsupportedVersion(version)
        }
    }
}

enum WorkspaceSchemaError: LocalizedError, Equatable, Sendable {
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            return "Unsupported workspace schema version \(version)."
        }
    }
}

struct WorkspaceSettings: Codable, Equatable, Sendable {
    var generationStartDate: Date
    var generationWeekCount: Int
    var dailyConstraints: [DailyConstraint]

    init(
        generationStartDate: Date,
        generationWeekCount: Int,
        dailyConstraints: [DailyConstraint]
    ) {
        self.generationStartDate = DateMath.startOfDay(generationStartDate)
        self.generationWeekCount = max(1, generationWeekCount)
        self.dailyConstraints = dailyConstraints
    }

    static func appDefault(referenceDate: Date = Date()) -> WorkspaceSettings {
        let normalizedReferenceDate = DateMath.startOfDay(referenceDate)
        let startDate = DateMath.startOfWeek(
            for: normalizedReferenceDate,
            weekStartsOn: ScheduleConstants.weekStartsOn
        )

        return WorkspaceSettings(
            generationStartDate: startDate,
            generationWeekCount: 1,
            dailyConstraints: WorkspaceState.defaultDailyConstraints
        )
    }

    private enum CodingKeys: String, CodingKey {
        case generationStartDate
        case generationWeekCount
        case dailyConstraints
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        generationStartDate = try DateMath.parseISODate(
            container.decode(String.self, forKey: .generationStartDate)
        )
        generationWeekCount = max(1, try container.decodeIfPresent(Int.self, forKey: .generationWeekCount) ?? 1)
        dailyConstraints = try container.decodeIfPresent([DailyConstraint].self, forKey: .dailyConstraints)
            ?? WorkspaceState.defaultDailyConstraints
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(DateMath.formatISODate(generationStartDate), forKey: .generationStartDate)
        try container.encode(generationWeekCount, forKey: .generationWeekCount)
        try container.encode(dailyConstraints, forKey: .dailyConstraints)
    }
}

struct WorkspaceState: Codable, Equatable, Sendable {
    var schema: WorkspaceSchema
    var staff: [Staff]
    var settings: WorkspaceSettings
    var generatedSchedule: SavedSchedule?
    var manualSchedule: SavedSchedule?
    var isManualScheduleStale: Bool

    init(
        referenceDate: Date = Date(),
        schema: WorkspaceSchema = .current,
        staff: [Staff]? = nil,
        settings: WorkspaceSettings? = nil,
        generatedSchedule: SavedSchedule? = nil,
        manualSchedule: SavedSchedule? = nil,
        isManualScheduleStale: Bool = false
    ) {
        self.schema = schema
        self.staff = staff ?? Self.defaultStaff
        self.settings = settings ?? WorkspaceSettings.appDefault(referenceDate: referenceDate)
        self.generatedSchedule = generatedSchedule
        self.manualSchedule = manualSchedule
        self.isManualScheduleStale = manualSchedule == nil ? false : isManualScheduleStale
    }

    static let empty = WorkspaceState()

    static let defaultDailyConstraints = [
        DailyConstraint(
            weekday: .monday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: 2),
                ShiftConstraint(role: .pct, count: 6)
            ]
        ),
        DailyConstraint(
            weekday: .tuesday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: 1),
                ShiftConstraint(role: .pct, count: 3)
            ]
        ),
        DailyConstraint(
            weekday: .wednesday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: 2),
                ShiftConstraint(role: .pct, count: 6)
            ]
        ),
        DailyConstraint(
            weekday: .thursday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: 1),
                ShiftConstraint(role: .pct, count: 3)
            ]
        ),
        DailyConstraint(
            weekday: .friday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: 2),
                ShiftConstraint(role: .pct, count: 6)
            ]
        ),
        DailyConstraint(
            weekday: .saturday,
            shiftConstraints: [
                ShiftConstraint(role: .rn, count: 1),
                ShiftConstraint(role: .pct, count: 3)
            ]
        )
    ]

    static let defaultStaff = [
        Staff(id: "rn-pat", name: "Pat", role: .rn),
        Staff(id: "rn-melissa", name: "Melissa", role: .rn),
        Staff(id: "rn-renee", name: "Renee", role: .rn),
        Staff(id: "pct-jose", name: "Jose", role: .pct),
        Staff(id: "pct-jessica", name: "Jessica", role: .pct),
        Staff(id: "pct-isaac", name: "Isaac", role: .pct),
        Staff(id: "pct-jacob", name: "Jacob", role: .pct),
        Staff(id: "pct-marisol", name: "Marisol", role: .pct),
        Staff(id: "pct-ikesha", name: "Ikesha", role: .pct),
        Staff(id: "pct-arturo", name: "Arturo", role: .pct)
    ]

    private enum CodingKeys: String, CodingKey {
        case schema
        case staff
        case settings
        case generatedSchedule
        case manualSchedule
        case isManualScheduleStale
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedSchema = try container.decodeIfPresent(WorkspaceSchema.self, forKey: .schema) ?? .current
        schema = try decodedSchema.migratedToCurrent()
        staff = try container.decodeIfPresent([Staff].self, forKey: .staff) ?? Self.defaultStaff
        settings = try container.decodeIfPresent(WorkspaceSettings.self, forKey: .settings)
            ?? WorkspaceSettings.appDefault()
        generatedSchedule = try container.decodeIfPresent(SavedSchedule.self, forKey: .generatedSchedule)
        manualSchedule = try container.decodeIfPresent(SavedSchedule.self, forKey: .manualSchedule)
        isManualScheduleStale = manualSchedule == nil
            ? false
            : (try container.decodeIfPresent(Bool.self, forKey: .isManualScheduleStale) ?? false)
    }

    var hasStaleManualScheduleWarning: Bool {
        manualSchedule != nil && isManualScheduleStale
    }

    var activeScheduleSource: ActiveScheduleSource? {
        if manualSchedule != nil {
            return .manual
        }

        if generatedSchedule != nil {
            return .generated
        }

        return nil
    }

    var activeSchedule: SavedSchedule? {
        manualSchedule ?? generatedSchedule
    }

    mutating func applyGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) {
        generatedSchedule = SavedSchedule(schedule: schedule, savedAt: savedAt)
        if manualSchedule == nil {
            isManualScheduleStale = false
        }
    }

    mutating func applyManualSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) {
        manualSchedule = SavedSchedule(schedule: schedule, savedAt: savedAt)
        isManualScheduleStale = false
    }

    mutating func replaceActiveScheduleDay(
        _ day: DaySchedule,
        savedAt: Date = Date()
    ) throws {
        try replaceActiveScheduleDays([day], savedAt: savedAt)
    }

    mutating func replaceActiveScheduleDays(
        _ days: [DaySchedule],
        savedAt: Date = Date()
    ) throws {
        guard var editedSchedule = activeSchedule?.schedule else {
            throw WorkspaceStateEditError.noActiveSchedule
        }

        let normalizedDays = days.map { day in
            DaySchedule(
                date: day.date,
                dayOfWeek: day.dayOfWeek,
                isClosed: day.isClosed,
                assignments: day.assignments
            )
        }

        for day in normalizedDays {
            let normalizedDate = DateMath.startOfDay(day.date)
            guard let dayIndex = editedSchedule.days.firstIndex(where: { $0.date == normalizedDate }) else {
                throw WorkspaceStateEditError.scheduleDayNotFound(
                    dateISO: DateMath.formatISODate(normalizedDate)
                )
            }

            editedSchedule.days[dayIndex] = day
        }

        applyManualSchedule(editedSchedule, savedAt: savedAt)
    }

    mutating func clearSchedules() {
        generatedSchedule = nil
        manualSchedule = nil
        isManualScheduleStale = false
    }

    mutating func updateStaff(
        id: String,
        mutate: (inout Staff) throws -> Void
    ) throws {
        guard let staffIndex = staff.firstIndex(where: { $0.id == id }) else {
            throw WorkspaceStateEditError.staffNotFound(id: id)
        }

        try mutate(&staff[staffIndex])
    }

    mutating func assignStaff(
        withID staffID: String,
        toActiveScheduleSlotOn date: Date,
        role: Role,
        position: Int,
        savedAt: Date = Date()
    ) throws {
        let staffMember = try staffForManualAssignment(id: staffID, role: role)

        try editActiveSchedule(savedAt: savedAt) { editedSchedule in
            let reference = ScheduleSlotReference(date: date, role: role, position: position)
            let slot = try Self.resolvedAssignmentSlot(in: editedSchedule, reference: reference)
            try Self.validateManualPlacement(
                of: staffMember,
                into: slot.assignment,
                on: date,
                in: editedSchedule,
                excluding: [(slot.dayIndex, slot.assignmentIndex)]
            )

            var updatedAssignment = slot.assignment
            updatedAssignment.staffId = staffMember.id
            updatedAssignment.staffName = staffMember.name
            editedSchedule.days[slot.dayIndex].assignments[slot.assignmentIndex] = updatedAssignment
        }
    }

    mutating func clearActiveScheduleSlot(
        on date: Date,
        role: Role,
        position: Int,
        savedAt: Date = Date()
    ) throws {
        try updateActiveScheduleSlot(
            on: date,
            role: role,
            position: position,
            savedAt: savedAt
        ) { assignment in
            Assignment.unfilled(
                role: assignment.role,
                position: assignment.position,
                hours: assignment.hours,
                isLocked: assignment.isLocked
            )
        }
    }

    mutating func lockActiveScheduleSlot(
        on date: Date,
        role: Role,
        position: Int,
        savedAt: Date = Date()
    ) throws {
        try updateActiveScheduleSlot(
            on: date,
            role: role,
            position: position,
            savedAt: savedAt
        ) { assignment in
            var updatedAssignment = assignment
            updatedAssignment.isLocked = true
            return updatedAssignment
        }
    }

    mutating func unlockActiveScheduleSlot(
        on date: Date,
        role: Role,
        position: Int,
        savedAt: Date = Date()
    ) throws {
        try updateActiveScheduleSlot(
            on: date,
            role: role,
            position: position,
            savedAt: savedAt
        ) { assignment in
            var updatedAssignment = assignment
            updatedAssignment.isLocked = false
            return updatedAssignment
        }
    }

    mutating func reassignActiveScheduleAssignment(
        from source: ScheduleSlotReference,
        to destination: ScheduleSlotReference,
        savedAt: Date = Date()
    ) throws {
        let staffPool = staff
        try editActiveSchedule(savedAt: savedAt) { editedSchedule in
            let sourceSlot = try Self.resolvedAssignmentSlot(in: editedSchedule, reference: source)
            let destinationSlot = try Self.resolvedAssignmentSlot(in: editedSchedule, reference: destination)

            try Self.validateUnlocked(sourceSlot.assignment, reference: source)
            try Self.validateUnlocked(destinationSlot.assignment, reference: destination)
            try Self.validateMatchingRoles(source: sourceSlot.assignment, destination: destinationSlot.assignment)

            guard sourceSlot.assignment.isUnfilled == false else {
                throw WorkspaceStateEditError.assignmentSourceUnfilled(
                    dateISO: source.dateISO,
                    role: source.role,
                    position: source.position
                )
            }

            guard destinationSlot.assignment.isUnfilled else {
                throw WorkspaceStateEditError.assignmentDestinationFilled(
                    dateISO: destination.dateISO,
                    role: destination.role,
                    position: destination.position
                )
            }

            editedSchedule.days[sourceSlot.dayIndex].assignments[sourceSlot.assignmentIndex] = Assignment.unfilled(
                role: sourceSlot.assignment.role,
                position: sourceSlot.assignment.position,
                slotType: sourceSlot.assignment.slotType,
                hours: sourceSlot.assignment.hours,
                isLocked: sourceSlot.assignment.isLocked
            )

            let sourceStaff = Self.manualAssignmentStaff(
                from: sourceSlot.assignment,
                in: staffPool
            )

            try Self.validateManualPlacement(
                of: sourceStaff,
                into: destinationSlot.assignment,
                on: destination.date,
                in: editedSchedule,
                excluding: Self.uniqueExclusions([
                    (sourceSlot.dayIndex, sourceSlot.assignmentIndex),
                    (destinationSlot.dayIndex, destinationSlot.assignmentIndex)
                ])
            )

            var updatedDestination = destinationSlot.assignment
            updatedDestination.staffId = sourceSlot.assignment.staffId
            updatedDestination.staffName = sourceSlot.assignment.staffName
            editedSchedule.days[destinationSlot.dayIndex].assignments[destinationSlot.assignmentIndex] = updatedDestination
        }
    }

    mutating func swapActiveScheduleAssignments(
        _ first: ScheduleSlotReference,
        with second: ScheduleSlotReference,
        savedAt: Date = Date()
    ) throws {
        let staffPool = staff
        try editActiveSchedule(savedAt: savedAt) { editedSchedule in
            let firstSlot = try Self.resolvedAssignmentSlot(in: editedSchedule, reference: first)
            let secondSlot = try Self.resolvedAssignmentSlot(in: editedSchedule, reference: second)

            try Self.validateUnlocked(firstSlot.assignment, reference: first)
            try Self.validateUnlocked(secondSlot.assignment, reference: second)
            try Self.validateMatchingRoles(source: firstSlot.assignment, destination: secondSlot.assignment)

            var updatedFirst = firstSlot.assignment
            updatedFirst.staffId = secondSlot.assignment.staffId
            updatedFirst.staffName = secondSlot.assignment.staffName

            var updatedSecond = secondSlot.assignment
            updatedSecond.staffId = firstSlot.assignment.staffId
            updatedSecond.staffName = firstSlot.assignment.staffName

            let firstStaff = Self.manualAssignmentStaff(
                from: firstSlot.assignment,
                in: staffPool
            )
            let secondStaff = Self.manualAssignmentStaff(
                from: secondSlot.assignment,
                in: staffPool
            )

            try Self.validateManualPlacement(
                of: secondStaff,
                into: firstSlot.assignment,
                on: first.date,
                in: editedSchedule,
                excluding: Self.uniqueExclusions([
                    (firstSlot.dayIndex, firstSlot.assignmentIndex),
                    (secondSlot.dayIndex, secondSlot.assignmentIndex)
                ])
            )
            try Self.validateManualPlacement(
                of: firstStaff,
                into: secondSlot.assignment,
                on: second.date,
                in: editedSchedule,
                excluding: Self.uniqueExclusions([
                    (firstSlot.dayIndex, firstSlot.assignmentIndex),
                    (secondSlot.dayIndex, secondSlot.assignmentIndex)
                ])
            )

            editedSchedule.days[firstSlot.dayIndex].assignments[firstSlot.assignmentIndex] = updatedFirst
            editedSchedule.days[secondSlot.dayIndex].assignments[secondSlot.assignmentIndex] = updatedSecond
        }
    }

    private static func manualAssignmentStaff(
        from assignment: Assignment,
        in staffPool: [Staff]
    ) -> Staff {
        if let staffMember = staffPool.first(where: { $0.id == assignment.staffId }) {
            return staffMember
        }

        return Staff(
            id: assignment.staffId,
            name: assignment.staffName,
            role: assignment.role
        )
    }

    private func staffForManualAssignment(id: String, role: Role) throws -> Staff {
        try Self.staffForManualAssignment(in: staff, id: id, role: role)
    }

    private static func staffForManualAssignment(
        in staffPool: [Staff],
        id: String,
        role: Role
    ) throws -> Staff {
        guard let staffMember = staffPool.first(where: { $0.id == id }) else {
            throw WorkspaceStateEditError.staffNotFound(id: id)
        }

        guard staffMember.role == role else {
            throw WorkspaceStateEditError.roleMismatch(expected: role, actual: staffMember.role)
        }

        return staffMember
    }

    private mutating func updateActiveScheduleSlot(
        on date: Date,
        role: Role,
        position: Int,
        savedAt: Date,
        mutate: (Assignment) -> Assignment
    ) throws {
        try editActiveSchedule(savedAt: savedAt) { editedSchedule in
            let slot = try Self.resolvedAssignmentSlot(
                in: editedSchedule,
                reference: ScheduleSlotReference(date: date, role: role, position: position)
            )
            editedSchedule.days[slot.dayIndex].assignments[slot.assignmentIndex] = mutate(slot.assignment)
        }
    }

    private mutating func editActiveSchedule(
        savedAt: Date,
        mutate: (inout ScheduleBlock) throws -> Void
    ) throws {
        guard var editedSchedule = activeSchedule?.schedule else {
            throw WorkspaceStateEditError.noActiveSchedule
        }

        try mutate(&editedSchedule)
        applyManualSchedule(editedSchedule, savedAt: savedAt)
    }

    private static func resolvedAssignmentSlot(
        in schedule: ScheduleBlock,
        reference: ScheduleSlotReference
    ) throws -> ResolvedAssignmentSlot {
        guard
            let dayIndex = schedule.days.firstIndex(where: { $0.date == reference.date }),
            let assignmentIndex = schedule.days[dayIndex].assignments.firstIndex(where: {
                $0.role == reference.role && $0.position == reference.position
            })
        else {
            throw WorkspaceStateEditError.assignmentSlotNotFound(
                dateISO: reference.dateISO,
                role: reference.role,
                position: reference.position
            )
        }

        return ResolvedAssignmentSlot(
            dayIndex: dayIndex,
            assignmentIndex: assignmentIndex,
            assignment: schedule.days[dayIndex].assignments[assignmentIndex]
        )
    }

    private static func validateUnlocked(_ assignment: Assignment, reference: ScheduleSlotReference) throws {
        guard assignment.isLocked == false else {
            throw WorkspaceStateEditError.assignmentSlotLocked(
                dateISO: reference.dateISO,
                role: reference.role,
                position: reference.position
            )
        }
    }

    private static func validateMatchingRoles(source: Assignment, destination: Assignment) throws {
        guard source.role == destination.role else {
            throw WorkspaceStateEditError.assignmentRoleMismatch(
                expected: source.role,
                actual: destination.role
            )
        }
    }

    private static func validateManualPlacement(
        of staffMember: Staff,
        into assignment: Assignment,
        on date: Date,
        in schedule: ScheduleBlock,
        excluding exclusions: [(dayIndex: Int, assignmentIndex: Int)]
    ) throws {
        let normalizedDate = DateMath.startOfDay(date)
        guard let dayIndex = schedule.days.firstIndex(where: { $0.date == normalizedDate }) else {
            throw WorkspaceStateEditError.scheduleDayNotFound(
                dateISO: DateMath.formatISODate(normalizedDate)
            )
        }

        let excludedIndexes = Set(exclusions.filter { $0.dayIndex == dayIndex }.map(\.assignmentIndex))
        let assignedStaffIDs: Set<String> = Set(
            schedule.days[dayIndex].assignments.enumerated().compactMap { index, existingAssignment in
                guard excludedIndexes.contains(index) == false, existingAssignment.isUnfilled == false else {
                    return nil
                }

                return existingAssignment.staffId
            }
        )

        let excludedAssignmentKeys = Set(
            exclusions.map { exclusion in
                RunningScheduleStats.exclusionKey(
                    dayIndex: exclusion.dayIndex,
                    assignmentIndex: exclusion.assignmentIndex
                )
            }
        )
        var runningStats = RunningScheduleStats()
        runningStats.absorb(schedule: schedule, excluding: excludedAssignmentKeys)
        let weekIndex = DateMath.weekIndex(
            for: normalizedDate,
            relativeTo: schedule.startDate,
            weekStartsOn: ScheduleConstants.weekStartsOn
        )

        let validator = ShiftSwapValidator()
        let result = validator.evaluateAssignmentPlacement(
            staff: staffMember,
            assignment: assignment,
            on: normalizedDate,
            assignedStaffIDs: assignedStaffIDs,
            weekIndex: weekIndex,
            runningStats: runningStats
        )

        if let reason = result.rejectionReasons.first {
            throw WorkspaceStateEditError.assignmentViolatesEligibility(
                dateISO: DateMath.formatISODate(normalizedDate),
                role: assignment.role,
                position: assignment.position,
                reason: reason
            )
        }
    }

    private static func uniqueExclusions(
        _ exclusions: [(dayIndex: Int, assignmentIndex: Int)]
    ) -> [(dayIndex: Int, assignmentIndex: Int)] {
        var seen: Set<String> = []
        return exclusions.filter { exclusion in
            let key = "\(exclusion.dayIndex)-\(exclusion.assignmentIndex)"
            return seen.insert(key).inserted
        }
    }
}

private struct ResolvedAssignmentSlot {
    let dayIndex: Int
    let assignmentIndex: Int
    let assignment: Assignment
}
