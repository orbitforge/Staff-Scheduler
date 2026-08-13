import Foundation

protocol AppRepository {
    func loadWorkspaceState() throws -> WorkspaceState
    func saveWorkspaceState(_ state: WorkspaceState) throws
    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws
    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws
    func clearSchedules() throws
    func clearWorkspaceState() throws
}

extension AppRepository {
    func saveGeneratedSchedule(_ schedule: ScheduleBlock) throws {
        try saveGeneratedSchedule(schedule, savedAt: Date())
    }

    func saveManualSchedule(_ schedule: ScheduleBlock) throws {
        try saveManualSchedule(schedule, savedAt: Date())
    }

    func clearWorkspaceState() throws {
        // Repositories without persisted workspace storage can treat this as a no-op.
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

    func clearWorkspaceState() throws {
        try store.clear()
    }

    func importWorkspaceState(from data: Data) throws {
        try store.importWorkspaceState(from: data)
    }

    func exportWorkspaceState() throws -> Data {
        try store.exportWorkspaceState(try loadWorkspaceState())
    }
}
