import Foundation

protocol AppRepository {
    func loadWorkspaceState() throws -> WorkspaceState
    func saveWorkspaceState(_ state: WorkspaceState) throws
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

    func saveWorkspaceState(_ state: WorkspaceState) throws {
        try store.save(state)
    }

    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) throws {
        var state = try loadWorkspaceState()
        state.applyGeneratedSchedule(schedule, savedAt: savedAt)
        try saveWorkspaceState(state)
    }

    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) throws {
        var state = try loadWorkspaceState()
        state.applyManualSchedule(schedule, savedAt: savedAt)
        try saveWorkspaceState(state)
    }

    func clearSchedules() throws {
        var state = try loadWorkspaceState()
        state.clearSchedules()
        try saveWorkspaceState(state)
    }
}
