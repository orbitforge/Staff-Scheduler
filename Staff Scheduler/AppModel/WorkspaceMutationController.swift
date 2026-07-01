import Foundation

struct WorkspaceStateMutationEffect: Equatable {
    let updatedState: WorkspaceState
    let shouldMarkManualScheduleStale: Bool
}

struct ManualScheduleMutationEffect: Equatable {
    let manualSchedule: SavedSchedule
    let shouldClearStaleManualScheduleWarning: Bool
}

struct WorkspaceMutationController {
    func prepareWorkspaceStateMutation(
        from currentState: WorkspaceState,
        markManualScheduleStale: Bool = false,
        mutate: (inout WorkspaceState) throws -> Void
    ) throws -> WorkspaceStateMutationEffect {
        var updatedState = currentState
        try mutate(&updatedState)

        let shouldMarkManualScheduleStale = markManualScheduleStale
            && updatedState.manualSchedule != nil
            && (updatedState.staff != currentState.staff || updatedState.settings != currentState.settings)

        if shouldMarkManualScheduleStale {
            updatedState.isManualScheduleStale = true
        }

        if updatedState.manualSchedule == nil {
            updatedState.isManualScheduleStale = false
        }

        return WorkspaceStateMutationEffect(
            updatedState: updatedState,
            shouldMarkManualScheduleStale: shouldMarkManualScheduleStale
        )
    }

    func prepareManualScheduleMutation(
        from currentState: WorkspaceState,
        clearStaleManualScheduleWarning: Bool = false,
        mutate: (inout WorkspaceState) throws -> Void
    ) throws -> ManualScheduleMutationEffect? {
        var updatedState = currentState
        try mutate(&updatedState)

        guard let manualSchedule = updatedState.manualSchedule else {
            return nil
        }

        return ManualScheduleMutationEffect(
            manualSchedule: manualSchedule,
            shouldClearStaleManualScheduleWarning: clearStaleManualScheduleWarning
        )
    }

    func reconciledStaleManualScheduleWarning(
        currentValue: Bool,
        workspaceState: WorkspaceState
    ) -> Bool {
        workspaceState.hasStaleManualScheduleWarning
    }
}
