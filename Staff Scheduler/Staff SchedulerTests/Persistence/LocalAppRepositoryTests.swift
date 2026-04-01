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

        #expect(state == .empty)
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

        try repository.saveGeneratedSchedule(makeSchedule(startISO: "2026-04-01"))
        try repository.saveManualSchedule(makeSchedule(startISO: "2026-04-08"))

        try repository.clearSchedules()

        let loaded = try repository.loadWorkspaceState()
        #expect(loaded == .empty)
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
