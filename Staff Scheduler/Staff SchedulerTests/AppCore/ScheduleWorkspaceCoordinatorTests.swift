#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct ScheduleWorkspaceCoordinatorTests {
    @Test
    func hydrateLoadsWorkspaceStateFromRepository() throws {
        let generated = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-01"),
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        let manual = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-10")
        )
        let settings = WorkspaceSettings(
            generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
            generationWeekCount: 2,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
            ]
        )
        let staff = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
            SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
        ]
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: staff,
                settings: settings,
                generatedSchedule: generated,
                manualSchedule: manual
            )
        )
        var coordinator = ScheduleWorkspaceCoordinator(repository: repository)

        try coordinator.hydrateFromRepository()

        #expect(coordinator.workspaceState.schema == .current)
        #expect(coordinator.workspaceState.staff == staff)
        #expect(coordinator.workspaceState.settings == settings)
        #expect(coordinator.workspaceState.generatedSchedule == generated)
        #expect(coordinator.workspaceState.manualSchedule == manual)
        #expect(coordinator.activeSchedule == manual)
        #expect(coordinator.activeScheduleSource == .manual)
    }

    @Test
    func hydrateSurfacesMalformedWorkspacePayloadWithoutReplacingCurrentState() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: [
                    SchedulingTestFixtures.makeStaff(id: "rn-loaded", name: "RN Loaded", role: .rn)
                ]
            ),
            loadError: WorkspaceStateStoreLoadError.malformedPayload("bad json")
        )
        var coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: currentState
        )

        do {
            try coordinator.hydrateFromRepository()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.malformedPayload {
            #expect(coordinator.workspaceState == currentState)
        }
    }

    @Test
    func hydrateSurfacesUnsupportedWorkspaceSchemaVersionWithoutReplacingCurrentState() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            loadError: WorkspaceStateStoreLoadError.unsupportedSchemaVersion(999)
        )
        var coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: currentState
        )

        do {
            try coordinator.hydrateFromRepository()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.unsupportedSchemaVersion(let version) {
            #expect(version == 999)
            #expect(coordinator.workspaceState == currentState)
        }
    }

    @Test
    func discardPersistedWorkspaceAndResetStateRecoversFromMalformedWorkspacePayload() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: [
                    SchedulingTestFixtures.makeStaff(id: "rn-loaded", name: "RN Loaded", role: .rn)
                ]
            ),
            loadError: WorkspaceStateStoreLoadError.malformedPayload("bad json")
        )
        var coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: currentState
        )

        do {
            try coordinator.hydrateFromRepository()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.malformedPayload {
            #expect(coordinator.workspaceState == currentState)
        }

        try coordinator.discardPersistedWorkspaceAndResetState()

        #expect(repository.clearWorkspaceStateCallCount == 1)
        #expect(coordinator.workspaceState == .empty)

        try coordinator.hydrateFromRepository()

        #expect(coordinator.workspaceState == .empty)
        #expect(coordinator.activeSchedule == nil)
        #expect(coordinator.activeScheduleSource == nil)
    }

    @Test
    func saveWorkspaceStatePersistsAndUpdatesInMemoryStateAtomically() throws {
        let repository = InMemoryAppRepository()
        var coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-7", name: "RN 7", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-26"),
                generationWeekCount: 3,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 1)
                ]
            )
        )

        try coordinator.saveWorkspaceState(state)

        #expect(repository.workspaceSaveCallCount == 1)
        #expect(coordinator.workspaceState == state)
    }

    @Test
    func saveGeneratedSchedulePersistsAndUpdatesInMemoryState() throws {
        let repository = InMemoryAppRepository()
        var coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let generated = makeSchedule(startISO: "2026-04-01")

        try coordinator.saveGeneratedSchedule(
            generated,
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )

        #expect(repository.generatedSaveCallCount == 1)
        #expect(coordinator.workspaceState.generatedSchedule?.schedule == generated)
        #expect(coordinator.activeScheduleSource == .generated)
    }

    @Test
    func saveManualSchedulePersistsAndBecomesActiveSchedule() throws {
        let repository = InMemoryAppRepository()
        var coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let generated = makeSchedule(startISO: "2026-04-01")
        let manual = makeSchedule(startISO: "2026-04-08")

        try coordinator.saveGeneratedSchedule(
            generated,
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        try coordinator.saveManualSchedule(
            manual,
            savedAt: SchedulingTestFixtures.date("2026-04-10")
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(coordinator.workspaceState.generatedSchedule?.schedule == generated)
        #expect(coordinator.workspaceState.manualSchedule?.schedule == manual)
        #expect(coordinator.activeSchedule?.schedule == manual)
        #expect(coordinator.activeScheduleSource == .manual)
    }

    @Test
    func clearSchedulesClearsRepositoryAndInMemoryState() throws {
        let staff = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
        ]
        let settings = WorkspaceSettings(
            generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
            generationWeekCount: 2,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 1)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: staff,
                settings: settings,
                generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01")),
                manualSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-08"))
            )
        )
        var coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: WorkspaceState(
                staff: staff,
                settings: settings,
                generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01")),
                manualSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-08"))
            )
        )

        try coordinator.clearSchedules()

        #expect(repository.clearCallCount == 1)
        #expect(coordinator.workspaceState.generatedSchedule == nil)
        #expect(coordinator.workspaceState.manualSchedule == nil)
        #expect(coordinator.workspaceState.staff == staff)
        #expect(coordinator.workspaceState.settings == settings)
        #expect(coordinator.activeSchedule == nil)
        #expect(coordinator.activeScheduleSource == nil)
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

private final class InMemoryAppRepository: AppRepository {
    private var state: WorkspaceState
    private var loadErrors: [Error]
    private(set) var workspaceSaveCallCount = 0
    private(set) var generatedSaveCallCount = 0
    private(set) var manualSaveCallCount = 0
    private(set) var clearCallCount = 0
    private(set) var clearWorkspaceStateCallCount = 0

    init(
        initialState: WorkspaceState = .empty,
        loadError: Error? = nil,
        loadErrors: [Error] = []
    ) {
        self.state = initialState
        self.loadErrors = loadErrors
        if let loadError {
            self.loadErrors.append(loadError)
        }
    }

    func loadWorkspaceState() throws -> WorkspaceState {
        if loadErrors.isEmpty == false {
            throw loadErrors.removeFirst()
        }

        return state
    }

    func saveWorkspaceState(_ state: WorkspaceState) throws {
        workspaceSaveCallCount += 1
        self.state = state
    }

    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {
        generatedSaveCallCount += 1
        state.applyGeneratedSchedule(schedule, savedAt: savedAt)
    }

    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {
        manualSaveCallCount += 1
        state.applyManualSchedule(schedule, savedAt: savedAt)
    }

    func clearSchedules() throws {
        clearCallCount += 1
        state.clearSchedules()
    }

    func clearWorkspaceState() throws {
        clearWorkspaceStateCallCount += 1
        state = .empty
    }
}
#endif
