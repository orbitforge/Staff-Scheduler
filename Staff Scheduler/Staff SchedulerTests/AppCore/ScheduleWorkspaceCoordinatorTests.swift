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
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(generatedSchedule: generated, manualSchedule: manual)
        )
        var coordinator = ScheduleWorkspaceCoordinator(repository: repository)

        try coordinator.hydrateFromRepository()

        #expect(coordinator.workspaceState.generatedSchedule == generated)
        #expect(coordinator.workspaceState.manualSchedule == manual)
        #expect(coordinator.activeSchedule == manual)
        #expect(coordinator.activeScheduleSource == .manual)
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
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01")),
                manualSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-08"))
            )
        )
        var coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: WorkspaceState(
                generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01")),
                manualSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-08"))
            )
        )

        try coordinator.clearSchedules()

        #expect(repository.clearCallCount == 1)
        #expect(coordinator.workspaceState == .empty)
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
    private(set) var generatedSaveCallCount = 0
    private(set) var manualSaveCallCount = 0
    private(set) var clearCallCount = 0

    init(initialState: WorkspaceState = .empty) {
        self.state = initialState
    }

    func loadWorkspaceState() throws -> WorkspaceState {
        state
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
}
#endif
