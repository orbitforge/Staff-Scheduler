import Foundation

protocol AppRepository {
    func loadWorkspaceState() throws -> WorkspaceState
    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws
    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws
    func clearSchedules() throws
}

extension AppRepository {
    func saveGeneratedSchedule(_ schedule: ScheduleBlock) throws {
        try saveGeneratedSchedule(schedule, savedAt: Date())
    }

    func saveManualSchedule(_ schedule: ScheduleBlock) throws {
        try saveManualSchedule(schedule, savedAt: Date())
    }
}

struct LocalAppRepository: AppRepository {
    private let store: WorkspaceStateStore

    init(store: WorkspaceStateStore = FileWorkspaceStateStore.defaultStore()) {
        self.store = store
    }

    func loadWorkspaceState() throws -> WorkspaceState {
        try store.load() ?? .empty
    }

    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) throws {
        var state = try loadWorkspaceState()
        state.generatedSchedule = SavedSchedule(schedule: schedule, savedAt: savedAt)
        try store.save(state)
    }

    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) throws {
        var state = try loadWorkspaceState()
        state.manualSchedule = SavedSchedule(schedule: schedule, savedAt: savedAt)
        try store.save(state)
    }

    func clearSchedules() throws {
        try store.clear()
    }
}
