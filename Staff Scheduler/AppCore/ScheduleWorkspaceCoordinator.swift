import Foundation

enum WorkspaceHydrationError: LocalizedError, Equatable, Sendable {
    case malformedPayload
    case unsupportedSchemaVersion(Int)

    init(loadError: WorkspaceStateStoreLoadError) {
        switch loadError {
        case .malformedPayload:
            self = .malformedPayload
        case .unsupportedSchemaVersion(let version):
            self = .unsupportedSchemaVersion(version)
        }
    }

    var errorDescription: String? {
        switch self {
        case .malformedPayload:
            return "Saved workspace could not be loaded because the workspace file is malformed."
        case .unsupportedSchemaVersion(let version):
            return "Saved workspace could not be loaded because schema version \(version) is unsupported."
        }
    }
}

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
        do {
            workspaceState = try repository.loadWorkspaceState()
        } catch let error as WorkspaceStateStoreLoadError {
            throw WorkspaceHydrationError(loadError: error)
        }
    }

    mutating func discardPersistedWorkspaceAndResetState() throws {
        try repository.clearWorkspaceState()
        workspaceState = .empty
    }

    mutating func saveWorkspaceState(_ state: WorkspaceState) throws {
        try repository.saveWorkspaceState(state)
        workspaceState = state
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
