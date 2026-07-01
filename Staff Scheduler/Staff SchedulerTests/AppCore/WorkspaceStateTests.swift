#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct WorkspaceStateTests {
    @Test
    func initDefaultsToEditableWorkspaceWithoutSchedules() {
        let state = WorkspaceState(referenceDate: SchedulingTestFixtures.date("2026-04-02"))

        #expect(state.schema == .current)
        #expect(state.generatedSchedule == nil)
        #expect(state.manualSchedule == nil)
        #expect(state.staff.count == 10)
        #expect(DateMath.formatISODate(state.settings.generationStartDate) == "2026-03-29")
        #expect(state.settings.generationWeekCount == 1)
        #expect(state.settings.dailyConstraints.count == 6)
        #expect(state.activeSchedule == nil)
        #expect(state.activeScheduleSource == nil)
        #expect(state.isManualScheduleStale == false)
    }

    @Test
    func defaultDailyConstraintsMatchClinicSchedule() {
        let state = WorkspaceState(referenceDate: SchedulingTestFixtures.date("2026-04-02"))

        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .sunday }) == nil)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .monday })?.requirement(for: .rn) == 2)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .monday })?.requirement(for: .pct) == 6)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .tuesday })?.requirement(for: .rn) == 1)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .tuesday })?.requirement(for: .pct) == 3)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .wednesday })?.requirement(for: .rn) == 2)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .wednesday })?.requirement(for: .pct) == 6)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .thursday })?.requirement(for: .rn) == 1)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .thursday })?.requirement(for: .pct) == 3)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .friday })?.requirement(for: .rn) == 2)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .friday })?.requirement(for: .pct) == 6)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .saturday })?.requirement(for: .rn) == 1)
        #expect(state.settings.dailyConstraints.first(where: { $0.weekday == .saturday })?.requirement(for: .pct) == 3)
    }

    @Test
    func activeSchedulePrefersManualScheduleOverGeneratedSchedule() {
        let generated = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-01"),
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        let manual = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-10")
        )
        let state = WorkspaceState(generatedSchedule: generated, manualSchedule: manual)

        #expect(state.activeSchedule == manual)
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func applyGeneratedAndManualScheduleUpdatesStateDeterministically() {
        let staff = [
            SchedulingTestFixtures.makeStaff(id: "rn-custom", name: "RN Custom", role: .rn)
        ]
        let settings = WorkspaceSettings(
            generationStartDate: SchedulingTestFixtures.date("2026-04-15"),
            generationWeekCount: 3,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 1)
            ]
        )
        var state = WorkspaceState(
            staff: staff,
            settings: settings
        )
        let generated = makeSchedule(startISO: "2026-04-01")
        let manual = makeSchedule(startISO: "2026-04-08")

        state.applyGeneratedSchedule(generated, savedAt: SchedulingTestFixtures.date("2026-04-03"))
        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.activeScheduleSource == .generated)
        #expect(state.isManualScheduleStale == false)

        state.applyManualSchedule(manual, savedAt: SchedulingTestFixtures.date("2026-04-10"))
        #expect(state.manualSchedule?.schedule == manual)
        #expect(state.activeScheduleSource == .manual)
        #expect(state.isManualScheduleStale == false)

        state.clearSchedules()
        #expect(state.generatedSchedule == nil)
        #expect(state.manualSchedule == nil)
        #expect(state.isManualScheduleStale == false)
        #expect(state.staff == staff)
        #expect(state.settings == settings)
        #expect(state.schema == .current)
    }

    @Test
    func updateStaffMutationsCoverPTOPreferencesBlockedDaysFloatDaysAndRequestedDays() throws {
        let ptoDate = SchedulingTestFixtures.date("2026-04-17")
        let requestedDate = SchedulingTestFixtures.date("2026-04-18")
        var state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(
                    id: "pct-1",
                    name: "PCT 1",
                    role: .pct
                )
            ]
        )

        try state.updateStaff(id: "pct-1") { staff in
            staff.canOpen = false
            staff.canClose = false
            staff.isFloat = true
            staff.setPTO(ptoDate, isEnabled: true)
            staff.setBlockedDay(.monday, isEnabled: true)
            staff.setFloatDay(.tuesday, isEnabled: true)
            staff.setRequestedDay(on: requestedDate, shiftPreference: .close)
            staff.preferences.preferThreeDays = true
            staff.preferences.wantExtraShifts = true
            staff.preferences.preferFourDaysInARow = true
            staff.preferences.maxTwoConsecutive = true
            staff.preferences.maximizeSaturdays = true
        }

        #expect(state.staff[0].canOpen == false)
        #expect(state.staff[0].canClose == false)
        #expect(state.staff[0].isFloat == true)
        #expect(state.staff[0].hasPTO(on: ptoDate) == true)
        #expect(state.staff[0].blockedDays == [.monday])
        #expect(state.staff[0].floatDays == [.tuesday])
        #expect(state.staff[0].requestedDay(on: requestedDate)?.shiftPreference == .close)
        #expect(state.staff[0].preferences == StaffPreferences(
            preferThreeDays: true,
            wantExtraShifts: true,
            preferFourDaysInARow: true,
            maxTwoConsecutive: true,
            maximizeSaturdays: true
        ))

        try state.updateStaff(id: "pct-1") { staff in
            staff.setPTO(ptoDate, isEnabled: false)
            staff.setBlockedDay(.monday, isEnabled: false)
            staff.setFloatDay(.tuesday, isEnabled: false)
            staff.removeRequestedDay(on: requestedDate)
        }

        #expect(state.staff[0].hasPTO(on: ptoDate) == false)
        #expect(state.staff[0].blockedDays.isEmpty)
        #expect(state.staff[0].floatDays.isEmpty)
        #expect(state.staff[0].requestedDay(on: requestedDate) == nil)
    }

    @Test
    func assignActiveScheduleSlotCreatesManualOverrideWithoutMutatingGeneratedSchedule() throws {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment.unfilled(role: .rn, position: 0, hours: 12)
                    ]
                )
            ]
        )
        let assignee = SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn)
        var state = WorkspaceState(
            staff: [assignee],
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        try state.assignStaff(
            withID: "rn-2",
            toActiveScheduleSlotOn: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0,
            savedAt: SchedulingTestFixtures.date("2026-04-04")
        )

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-04"))
        #expect(state.manualSchedule?.schedule.days[0].assignments[0] == Assignment(
            role: .rn,
            position: 0,
            staffId: "rn-2",
            staffName: "RN 2",
            hours: 12
        ))
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func reassignActiveScheduleAssignmentMovesStaffIntoEmptySameRoleSlotWithoutMutatingGeneratedSchedule() throws {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12),
                        Assignment.unfilled(role: .rn, position: 1, hours: 8)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        try state.reassignActiveScheduleAssignment(
            from: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
            to: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 1),
            savedAt: SchedulingTestFixtures.date("2026-04-04")
        )

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-04"))
        #expect(state.manualSchedule?.schedule.days[0].assignments == [
            Assignment.unfilled(role: .rn, position: 0, hours: 12),
            Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1", hours: 8)
        ])
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func swapActiveScheduleAssignmentsExchangesSameRoleStaffWithoutMutatingGeneratedSchedule() throws {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8),
                        Assignment(role: .pct, position: 1, staffId: "pct-2", staffName: "PCT 2", hours: 10)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        try state.swapActiveScheduleAssignments(
            ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0),
            with: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 1),
            savedAt: SchedulingTestFixtures.date("2026-04-04")
        )

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-04"))
        #expect(state.manualSchedule?.schedule.days[0].assignments == [
            Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT 2", hours: 8),
            Assignment(role: .pct, position: 1, staffId: "pct-1", staffName: "PCT 1", hours: 10)
        ])
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func swapActiveScheduleAssignmentsRejectsCrossRoleAndDoesNotPartiallyMutate() {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12),
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        do {
            try state.swapActiveScheduleAssignments(
                ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
                with: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0),
                savedAt: SchedulingTestFixtures.date("2026-04-04")
            )
            Issue.record("Expected cross-role swap to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentRoleMismatch(expected: .rn, actual: .pct))
        }

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule == nil)
        #expect(state.activeScheduleSource == .generated)
    }

    @Test
    func reassignActiveScheduleAssignmentRejectsCrossRoleAndDoesNotPartiallyMutate() {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12),
                        Assignment.unfilled(role: .pct, position: 0, hours: 8)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        do {
            try state.reassignActiveScheduleAssignment(
                from: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
                to: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0),
                savedAt: SchedulingTestFixtures.date("2026-04-04")
            )
            Issue.record("Expected cross-role reassignment to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentRoleMismatch(expected: .rn, actual: .pct))
        }

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule == nil)
        #expect(state.activeScheduleSource == .generated)
    }

    @Test
    func reassignActiveScheduleAssignmentRejectsLockedSlotAndDoesNotPartiallyMutate() {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12, isLocked: true),
                        Assignment.unfilled(role: .rn, position: 1, hours: 8)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        do {
            try state.reassignActiveScheduleAssignment(
                from: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
                to: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 1),
                savedAt: SchedulingTestFixtures.date("2026-04-04")
            )
            Issue.record("Expected locked-slot reassignment to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentSlotLocked(
                dateISO: "2026-04-01",
                role: .rn,
                position: 0
            ))
        }

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule == nil)
        #expect(state.activeScheduleSource == .generated)
    }

    @Test
    func swapActiveScheduleAssignmentsRejectsLockedSlotAndDoesNotPartiallyMutate() {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8),
                        Assignment(role: .pct, position: 1, staffId: "pct-2", staffName: "PCT 2", hours: 10, isLocked: true)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        do {
            try state.swapActiveScheduleAssignments(
                ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0),
                with: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 1),
                savedAt: SchedulingTestFixtures.date("2026-04-04")
            )
            Issue.record("Expected locked-slot swap to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentSlotLocked(
                dateISO: "2026-04-01",
                role: .pct,
                position: 1
            ))
        }

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule == nil)
        #expect(state.activeScheduleSource == .generated)
    }

    @Test
    func reassignActiveScheduleAssignmentRejectsCloserSlotWhenSourceStaffCannotClose() {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(
                            role: .rn,
                            position: 1,
                            slotType: .standard,
                            staffId: "rn-1",
                            staffName: "RN 1",
                            hours: 12
                        ),
                        Assignment.unfilled(
                            role: .rn,
                            position: 5,
                            slotType: .closer,
                            hours: 8
                        )
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", canClose: false)
            ],
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        do {
            try state.reassignActiveScheduleAssignment(
                from: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 1),
                to: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 5),
                savedAt: SchedulingTestFixtures.date("2026-04-04")
            )
            Issue.record("Expected closer-slot reassignment to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentViolatesEligibility(
                dateISO: "2026-04-01",
                role: .rn,
                position: 5,
                reason: .missingCloserQualification
            ))
            #expect(error.localizedDescription == "RN slot 6 on 2026-04-01 cannot be moved there because the staff member cannot work closer shifts.")
        }

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule == nil)
        #expect(state.activeScheduleSource == .generated)
    }

    @Test
    func clearActiveScheduleSlotRestoresUnfilledAssignmentInManualSchedule() throws {
        let manual = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8.5)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            manualSchedule: SavedSchedule(
                schedule: manual,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        try state.clearActiveScheduleSlot(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .pct,
            position: 0,
            savedAt: SchedulingTestFixtures.date("2026-04-05")
        )

        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-05"))
        #expect(state.manualSchedule?.schedule.days[0].assignments[0] == Assignment.unfilled(
            role: .pct,
            position: 0,
            hours: 8.5
        ))
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func lockAndUnlockActiveScheduleSlotPersistThroughManualSchedule() throws {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12)
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            )
        )

        try state.lockActiveScheduleSlot(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0,
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-03"))
        #expect(state.manualSchedule?.schedule.days[0].assignments[0].isLocked == true)
        #expect(state.activeScheduleSource == .manual)

        try state.unlockActiveScheduleSlot(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0,
            savedAt: SchedulingTestFixtures.date("2026-04-04")
        )

        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-04"))
        #expect(state.manualSchedule?.schedule.days[0].assignments[0].isLocked == false)
        #expect(state.manualSchedule?.schedule.days[0].assignments[0].staffId == "rn-1")
        #expect(state.manualSchedule?.schedule.days[0].assignments[0].staffName == "RN 1")
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func replaceActiveScheduleDayCreatesManualOverrideWithoutMutatingGeneratedSchedule() throws {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-02"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        try state.replaceActiveScheduleDay(
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-02"),
                assignments: [
                    Assignment(
                        role: .pct,
                        position: 0,
                        staffId: "pct-2",
                        staffName: "PCT 2",
                        isLocked: true
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-04")
        )

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-04"))
        #expect(state.manualSchedule?.schedule.days[0] == generated.days[0])
        #expect(state.manualSchedule?.schedule.days[1].assignments == [
            Assignment(
                role: .pct,
                position: 0,
                staffId: "pct-2",
                staffName: "PCT 2",
                isLocked: true
            )
        ])
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func replaceActiveScheduleDaysCreatesManualOverrideForOnlyTargetedDates() throws {
        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-9", staffName: "RN 9")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2")
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )

        try state.replaceActiveScheduleDays(
            [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3", isLocked: true)
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-4", staffName: "RN 4")
                    ]
                )
            ],
            savedAt: SchedulingTestFixtures.date("2026-04-04")
        )

        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-04"))
        #expect(state.manualSchedule?.schedule.days == [
            generated.days[0],
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-05"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3", isLocked: true)
                ]
            ),
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-06"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-4", staffName: "RN 4")
                ]
            )
        ])
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func codableRoundTripPreservesEditableWorkspaceAndSchedules() throws {
        let generatedBlock = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )

        let manualBlock = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-08"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-08"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", isLocked: true)
                    ]
                )
            ]
        )

        let state = WorkspaceState(
            schema: .current,
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-9", name: "RN 9", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-9", name: "PCT 9", role: .pct, blockedDays: [.friday])
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 2),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 2, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: generatedBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            ),
            manualSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-09")
            )
        )

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(WorkspaceState.self, from: data)

        #expect(decoded == state)
    }

    @Test
    func decodingLegacyWorkspacePayloadDefaultsSchemaToCurrentVersion() throws {
        let legacy = LegacyWorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-legacy", name: "RN Legacy", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-19"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-19"),
                savedAt: SchedulingTestFixtures.date("2026-04-20")
            ),
            manualSchedule: nil
        )

        let data = try JSONEncoder().encode(legacy)
        let decoded = try JSONDecoder().decode(WorkspaceState.self, from: data)

        #expect(decoded.schema == .current)
        #expect(decoded.staff == legacy.staff)
        #expect(decoded.settings == legacy.settings)
        #expect(decoded.generatedSchedule == legacy.generatedSchedule)
    }

    private func makeSchedule(startISO: String) -> ScheduleBlock {
        ScheduleBlock(
            startDate: SchedulingTestFixtures.date(startISO),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date(startISO),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )
    }
}

private struct LegacyWorkspaceState: Codable {
    var staff: [Staff]
    var settings: WorkspaceSettings
    var generatedSchedule: SavedSchedule?
    var manualSchedule: SavedSchedule?
}
#endif
