import Foundation

struct ScheduleWorkspaceCoordinator {
    private let repository: AppRepository
    private(set) var workspaceState: WorkspaceState

    init(
        repository: AppRepository = LocalAppRepository(),
        workspaceState: WorkspaceState = .empty
    ) {
        self.repository = repository
        self.workspaceState = workspaceState
    }

    var activeScheduleSource: ActiveScheduleSource? {
        workspaceState.activeScheduleSource
    }

    var activeSchedule: SavedSchedule? {
        workspaceState.activeSchedule
    }

    mutating func hydrateFromRepository() throws {
        workspaceState = try repository.loadWorkspaceState()
    }

    mutating func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) throws {
        try repository.saveGeneratedSchedule(schedule, savedAt: savedAt)
        workspaceState.applyGeneratedSchedule(schedule, savedAt: savedAt)
    }

    mutating func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) throws {
        try repository.saveManualSchedule(schedule, savedAt: savedAt)
        workspaceState.applyManualSchedule(schedule, savedAt: savedAt)
    }

    mutating func clearSchedules() throws {
        try repository.clearSchedules()
        workspaceState.clearSchedules()
    }
}
