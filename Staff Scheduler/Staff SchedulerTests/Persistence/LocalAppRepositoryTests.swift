#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct LocalAppRepositoryTests {
    @Test
    func loadWorkspaceStateReturnsEmptyWhenStoreIsEmpty() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)

        let state = try repository.loadWorkspaceState()

        #expect(state.schema == .current)
        #expect(state.generatedSchedule == nil)
        #expect(state.manualSchedule == nil)
        #expect(state.staff.isEmpty == false)
        #expect(state.settings.dailyConstraints.isEmpty == false)
    }

    @Test
    func saveWorkspaceStatePersistsEditableWorkspaceAtomically() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-3", name: "PCT 3", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            )
        )

        try repository.saveWorkspaceState(state)

        let loaded = try repository.loadWorkspaceState()
        #expect(loaded == state)
    }

    @Test
    func saveWorkspaceStateRoundTripsStaffPTOAndPreferenceFields() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let staff = SchedulingTestFixtures.makeStaff(
            id: "rn-9",
            name: "RN 9",
            role: .rn,
            canOpen: false,
            canClose: false,
            isFloat: true,
            floatDays: [.monday, .wednesday],
            blockedDays: [.tuesday],
            unavailableDates: [SchedulingTestFixtures.date("2026-04-17")],
            requestedDaysOn: [
                RequestedDayOn(date: SchedulingTestFixtures.date("2026-04-18"), shiftPreference: .close)
            ],
            preferences: StaffPreferences(
                preferThreeDays: true,
                wantExtraShifts: true,
                preferFourDaysInARow: true,
                maxTwoConsecutive: true,
                maximizeSaturdays: true
            )
        )
        let state = WorkspaceState(
            staff: [staff],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            )
        )

        try repository.saveWorkspaceState(state)

        let loaded = try repository.loadWorkspaceState()

        #expect(loaded == state)
        #expect(loaded.staff.first?.hasPTO(on: SchedulingTestFixtures.date("2026-04-17")) == true)
        #expect(loaded.staff.first?.requestedDay(on: SchedulingTestFixtures.date("2026-04-18"))?.shiftPreference == .close)
    }

    @Test
    func importWorkspaceStatePersistsCanonicalSchemaV1AfterValidation() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let importedState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-imported", name: "RN Imported", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-05-01"),
                generationWeekCount: 2,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            )
        )

        try repository.importWorkspaceState(from: try JSONEncoder().encode(importedState))

        #expect(try repository.loadWorkspaceState() == importedState)
    }

    @Test
    func importWorkspaceStateRejectsMalformedPayloadWithoutReplacingExistingState() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let existingState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-existing", name: "RN Existing", role: .rn)
            ]
        )
        try repository.saveWorkspaceState(existingState)

        do {
            try repository.importWorkspaceState(from: Data("not json".utf8))
            Issue.record("Expected malformed workspace import to fail.")
        } catch let error as WorkspaceStateStoreLoadError {
            if case .malformedPayload = error {
                // Expected.
            } else {
                Issue.record("Expected malformed payload error, got \(error).")
            }
        }

        #expect(try repository.loadWorkspaceState() == existingState)
    }

    @Test
    func importWorkspaceStateRejectsInvalidISODateAsMalformedWithoutReplacingExistingState() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let existingState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-existing", name: "RN Existing", role: .rn)
            ]
        )
        try repository.saveWorkspaceState(existingState)
        let payload = """
        {
          "schema": { "version": 1 },
          "staff": [],
          "settings": {
            "generationStartDate": "not-an-iso-date",
            "generationWeekCount": 1,
            "dailyConstraints": []
          }
        }
        """

        do {
            try repository.importWorkspaceState(from: Data(payload.utf8))
            Issue.record("Expected invalid ISO date import to fail as malformed.")
        } catch WorkspaceStateStoreLoadError.malformedPayload {
            #expect(true)
        }

        #expect(try repository.loadWorkspaceState() == existingState)
    }

    @Test
    func importWorkspaceStateRejectsUnsupportedSchemaWithoutReplacingExistingState() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let existingState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-existing", name: "RN Existing", role: .rn)
            ]
        )
        try repository.saveWorkspaceState(existingState)
        let unsupportedState = WorkspaceState(schema: WorkspaceSchema(version: 999))

        do {
            try repository.importWorkspaceState(from: try JSONEncoder().encode(unsupportedState))
            Issue.record("Expected unsupported schema import to fail.")
        } catch WorkspaceStateStoreLoadError.unsupportedSchemaVersion(let version) {
            #expect(version == 999)
        }

        #expect(try repository.loadWorkspaceState() == existingState)
    }

    @Test
    func exportWorkspaceStateEncodesCompleteCanonicalSchemaV1StateWithoutWriting() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-exported", name: "RN Exported", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-05-01"),
                generationWeekCount: 2,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-05-01"),
                savedAt: SchedulingTestFixtures.date("2026-05-02")
            ),
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-05-08"),
                savedAt: SchedulingTestFixtures.date("2026-05-09")
            ),
            isManualScheduleStale: true
        )
        try repository.saveWorkspaceState(state)

        let data = try repository.exportWorkspaceState()
        let decoded = try WorkspaceStateStoreCodec.decodeCanonicalWorkspaceState(from: data)

        #expect(decoded.schema == .current)
        #expect(decoded == state)
    }

    @Test
    func saveGeneratedSchedulePersistsGeneratedSchedule() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let schedule = makeSchedule(startISO: "2026-04-01")

        try repository.saveGeneratedSchedule(
            schedule,
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )

        let loaded = try repository.loadWorkspaceState()

        #expect(loaded.generatedSchedule?.schedule == schedule)
        #expect(loaded.generatedSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-03"))
        #expect(loaded.manualSchedule == nil)
    }

    @Test
    func saveGeneratedSchedulePreservesExistingStaffAndSettings() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-7", name: "RN 7", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-19"),
                generationWeekCount: 3,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 1)
                ]
            )
        )

        try repository.saveWorkspaceState(state)
        try repository.saveGeneratedSchedule(
            makeSchedule(startISO: "2026-04-19"),
            savedAt: SchedulingTestFixtures.date("2026-04-20")
        )

        let loaded = try repository.loadWorkspaceState()

        #expect(loaded.staff == state.staff)
        #expect(loaded.settings == state.settings)
        #expect(loaded.generatedSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-20"))
    }

    @Test
    func saveManualSchedulePreservesGeneratedSchedule() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)

        let generated = makeSchedule(startISO: "2026-04-01")
        let manual = makeSchedule(startISO: "2026-04-08")

        try repository.saveGeneratedSchedule(generated, savedAt: SchedulingTestFixtures.date("2026-04-03"))
        try repository.saveManualSchedule(manual, savedAt: SchedulingTestFixtures.date("2026-04-10"))

        let loaded = try repository.loadWorkspaceState()

        #expect(loaded.generatedSchedule?.schedule == generated)
        #expect(loaded.manualSchedule?.schedule == manual)
        #expect(loaded.manualSchedule?.savedAt == SchedulingTestFixtures.date("2026-04-10"))
    }

    @Test
    func clearSchedulesRemovesGeneratedAndManualSchedules() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 1)
                ]
            )
        )

        try repository.saveWorkspaceState(state)
        try repository.saveGeneratedSchedule(makeSchedule(startISO: "2026-04-01"))
        try repository.saveManualSchedule(makeSchedule(startISO: "2026-04-08"))

        try repository.clearSchedules()

        let loaded = try repository.loadWorkspaceState()
        #expect(loaded.generatedSchedule == nil)
        #expect(loaded.manualSchedule == nil)
        #expect(loaded.staff == state.staff)
        #expect(loaded.settings == state.settings)
    }

    @Test
    func clearWorkspaceStateRemovesPersistedWorkspaceAndFutureLoadsReturnEmptyState() throws {
        let store = InMemoryWorkspaceStateStore()
        let repository = LocalAppRepository(store: store)
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-9", name: "RN 9", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-19"),
                generationWeekCount: 3,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-19")),
            manualSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-26")),
            isManualScheduleStale: true
        )

        try repository.saveWorkspaceState(state)
        try repository.clearWorkspaceState()

        let loaded = try repository.loadWorkspaceState()

        #expect(loaded == .empty)
        #expect(loaded.schema == .current)
        #expect(loaded.generatedSchedule == nil)
        #expect(loaded.manualSchedule == nil)
        #expect(loaded.hasStaleManualScheduleWarning == false)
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

private final class InMemoryWorkspaceStateStore: WorkspaceStateStore {
    private var state: WorkspaceState?

    func load() throws -> WorkspaceState? {
        state
    }

    func save(_ state: WorkspaceState) throws {
        self.state = state
    }

    func clear() throws {
        state = nil
    }
}
#endif
