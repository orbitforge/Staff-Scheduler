#if canImport(Testing)
import Foundation
import SwiftUI
import Testing
@testable import Staff_Scheduler

struct RootWorkspaceViewTests {
    @Test
    func successfulWorkspaceExportPresentationConfirmsValidatedSave() {
        let presentation = WorkspaceExportPresentation(result: .exported)

        #expect(presentation.title == "Workspace Exported")
        #expect(presentation.detail.contains("validated JSON file"))
    }

    @Test
    func failedWorkspaceExportPresentationExplainsThatStateWasPreserved() {
        let presentation = WorkspaceExportPresentation(result: .failed)

        #expect(presentation.title == "Workspace Export Failed")
        #expect(presentation.detail.contains("current workspace was not changed"))
    }

    @Test
    func workspaceExportActionIsAvailableOnlyAfterSuccessfulHydration() {
        #expect(WorkspaceExportActionState(isHydrated: true, hydrationError: nil).isEnabled)
        #expect(WorkspaceExportActionState(isHydrated: false, hydrationError: nil).isEnabled == false)
        #expect(WorkspaceExportActionState(isHydrated: false, hydrationError: .malformedPayload).isEnabled == false)
        #expect(WorkspaceExportActionState(isHydrated: false, hydrationError: .unsupportedSchemaVersion(999)).isEnabled == false)
    }

    @Test
    func successfulWorkspaceExportActionEncodesAndWritesExactlyOnce() {
        var exportCount = 0
        var writeCount = 0
        let destination = URL(fileURLWithPath: "/tmp/workspace-export.json")
        let expectedData = Data("workspace".utf8)
        let action = WorkspaceExportFileAction(
            selectDestination: { destination },
            write: { data, url in
                writeCount += 1
                #expect(data == expectedData)
                #expect(url == destination)
            }
        )

        let result = action.perform {
            exportCount += 1
            return expectedData
        }

        #expect(result == .exported)
        #expect(exportCount == 1)
        #expect(writeCount == 1)
        #expect(WorkspaceExportPresentation(actionResult: result)?.result == .exported)
    }

    @Test
    func cancelledWorkspaceExportDoesNotEncodeWriteOrPresent() {
        var exportCount = 0
        var writeCount = 0
        let action = WorkspaceExportFileAction(
            selectDestination: { nil },
            write: { _, _ in writeCount += 1 }
        )

        let result = action.perform {
            exportCount += 1
            return Data()
        }

        #expect(result == .cancelled)
        #expect(exportCount == 0)
        #expect(writeCount == 0)
        #expect(WorkspaceExportPresentation(actionResult: result) == nil)
    }

    @Test
    func workspaceExportWriteFailureUsesOnlyWorkspaceFailurePresentation() {
        struct WriteFailure: LocalizedError {
            var errorDescription: String? { "Write failed." }
        }

        let action = WorkspaceExportFileAction(
            selectDestination: { URL(fileURLWithPath: "/tmp/workspace-export.json") },
            write: { _, _ in throw WriteFailure() }
        )

        let result = action.perform { Data("workspace".utf8) }
        let presentation = WorkspaceExportPresentation(actionResult: result)

        #expect(result == .failed("Write failed."))
        #expect(presentation?.result == .failed)
        #expect(presentation?.title == "Workspace Export Failed")
    }

    @Test
    func successfulWorkspaceImportPresentationConfirmsReplacement() {
        let presentation = WorkspaceImportPresentation(result: .imported)

        #expect(presentation.title == "Workspace Imported")
        #expect(presentation.detail.contains("replaced the current workspace"))
    }

    @Test
    func malformedWorkspaceImportPresentationExplainsThatStateWasPreserved() {
        let presentation = WorkspaceImportPresentation(result: .malformedPayload)

        #expect(presentation.title == "Workspace Import Failed")
        #expect(presentation.detail.contains("malformed"))
        #expect(presentation.detail.contains("current workspace was not changed"))
    }

    @Test
    func unsupportedWorkspaceImportPresentationPreservesVersionDistinction() {
        let presentation = WorkspaceImportPresentation(
            result: .unsupportedSchemaVersion(999)
        )

        #expect(presentation.title == "Workspace Import Failed")
        #expect(presentation.detail.contains("unsupported schema version 999"))
        #expect(presentation.detail.contains("current workspace was not changed"))
        #expect(presentation.detail.contains("malformed") == false)
    }

    @Test
    func workspaceImportActionIsAvailableOnlyAfterSuccessfulHydration() {
        #expect(WorkspaceImportActionState(isHydrated: true, hydrationError: nil).isEnabled)
        #expect(WorkspaceImportActionState(isHydrated: false, hydrationError: nil).isEnabled == false)
        #expect(WorkspaceImportActionState(isHydrated: false, hydrationError: .malformedPayload).isEnabled == false)
        #expect(WorkspaceImportActionState(isHydrated: false, hydrationError: .unsupportedSchemaVersion(999)).isEnabled == false)
    }

    @Test
    func workspaceImportPickerCancellationAndEmptySelectionAreSilent() {
        var readCount = 0
        var prepareCount = 0
        let action = WorkspaceImportFileAction { _ in
            readCount += 1
            return Data()
        }
        let prepare: (Data) throws -> WorkspaceImportCandidate = { _ in
            prepareCount += 1
            throw WorkspaceStateStoreLoadError.malformedPayload("must not prepare")
        }

        let cancelled = action.prepare(
            selection: .failure(CocoaError(.userCancelled)),
            prepareCandidate: prepare
        )
        let empty = action.prepare(
            selection: .success([]),
            prepareCandidate: prepare
        )

        if case .cancelled = cancelled {} else {
            Issue.record("Expected picker cancellation to be silent.")
        }
        if case .cancelled = empty {} else {
            Issue.record("Expected empty selection to be silent.")
        }
        #expect(readCount == 0)
        #expect(prepareCount == 0)
    }

    @Test
    func malformedAndUnsupportedWorkspaceSelectionsNeverProduceConfirmationCandidates() {
        let fileURL = URL(fileURLWithPath: "/tmp/workspace-import.json")
        let malformedAction = WorkspaceImportFileAction { _ in Data("malformed".utf8) }
        let unsupportedAction = WorkspaceImportFileAction { _ in Data("unsupported".utf8) }

        let malformed = malformedAction.prepare(selection: .success([fileURL])) { _ in
            throw WorkspaceStateStoreLoadError.malformedPayload("bad payload")
        }
        let unsupported = unsupportedAction.prepare(selection: .success([fileURL])) { _ in
            throw WorkspaceStateStoreLoadError.unsupportedSchemaVersion(999)
        }

        if case .malformedPayload = malformed {} else {
            Issue.record("Expected malformed import selection result.")
        }
        if case .unsupportedSchemaVersion(let version) = unsupported {
            #expect(version == 999)
        } else {
            Issue.record("Expected unsupported-schema import selection result.")
        }
    }

    @Test
    func workspaceImportConfirmationDetailUsesOnlyTheValueSummary() {
        let summary = WorkspaceImportSummary(
            staffCount: 1,
            generationWeekCount: 3,
            hasGeneratedSchedule: false,
            hasManualSchedule: true
        )

        let detail = WorkspaceImportConfirmation.detail(for: summary)

        #expect(detail.contains("1 staff member"))
        #expect(detail.contains("1 staff members") == false)
        #expect(detail.contains("3-week generation horizon"))
        #expect(detail.contains("generated schedule: not present"))
        #expect(detail.contains("manual schedule: present"))
        #expect(detail.contains("overwrite the current staff"))

        let pluralDetail = WorkspaceImportConfirmation.detail(
            for: WorkspaceImportSummary(
                staffCount: 2,
                generationWeekCount: 1,
                hasGeneratedSchedule: true,
                hasManualSchedule: false
            )
        )

        #expect(pluralDetail.contains("2 staff members"))
    }

    @Test
    func workspaceImportConfirmationCancellationDoesNotCommit() {
        var commitCount = 0

        let result = WorkspaceImportConfirmationAction().perform(decision: .cancel) {
            commitCount += 1
        }

        #expect(result == .cancelled)
        #expect(commitCount == 0)
    }

    @Test
    func workspaceImportConfirmationAcceptanceCommitsExactlyOnce() {
        var commitCount = 0

        let result = WorkspaceImportConfirmationAction().perform(decision: .confirm) {
            commitCount += 1
        }

        #expect(result == .imported)
        #expect(commitCount == 1)
    }

    @Test
    @MainActor
    func clearSchedulesButtonEntryRequestsConfirmationWithoutClearing() throws {
        let repository = RootWorkspaceViewTestRepository(
            initialState: WorkspaceState(
                generatedSchedule: SavedSchedule(
                    schedule: ScheduleBlock(
                        startDate: SchedulingTestFixtures.date("2026-04-01"),
                        weeks: 1,
                        days: []
                    )
                )
            )
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository)
        )
        try model.hydrate()

        var requestedRequest: ClearSchedulesConfirmationRequest?
        let entryAction = ClearSchedulesEntryAction { clear in
            let request = ClearSchedulesConfirmationRequest(clear: clear)
            requestedRequest = request
            return request
        }
        var buttonAction: (() -> Void)?
        let buttonBuilder: (@escaping () -> Void) -> AnyView = { action in
            buttonAction = action
            return AnyView(EmptyView())
        }
        let view = RootWorkspaceView(
            model: model,
            clearSchedulesEntryAction: entryAction,
            clearSchedulesButtonBuilder: buttonBuilder
        )

        _ = view.clearSchedulesButton
        guard let buttonAction else {
            Issue.record("Expected RootWorkspaceView to provide the Clear Schedules button action.")
            return
        }

        buttonAction()

        #expect(requestedRequest?.confirmation == ClearSchedulesConfirmation())
        #expect(repository.clearCallCount == 0)
        #expect(model.hasSchedule)
    }

    @Test
    func clearSchedulesEntryCancellationPerformsZeroClears() {
        var clearCount = 0

        let request = ClearSchedulesEntryAction().perform {
            clearCount += 1
        }
        let result = request.perform(decision: .cancel)

        #expect(result == .cancelled)
        #expect(clearCount == 0)
    }

    @Test
    func clearSchedulesEntryAcceptanceClearsExactlyOnce() {
        var clearCount = 0

        let request = ClearSchedulesEntryAction().perform {
            clearCount += 1
        }
        let result = request.perform(decision: .confirm)

        #expect(result == .cleared)
        #expect(clearCount == 1)
    }

    @Test
    func clearSchedulesConfirmationDescribesTheDestructiveOperation() {
        let confirmation = ClearSchedulesConfirmation()

        #expect(confirmation.title == "Clear Schedules?")
        #expect(confirmation.detail.contains("generated and manual schedules"))
        #expect(confirmation.detail.contains("cannot be undone"))
    }

    @Test
    func malformedHydrationRecoveryPresentationExplainsTheRecoveryChoice() {
        let presentation = WorkspaceHydrationRecoveryPresentation(error: .malformedPayload)

        #expect(presentation?.title == "Workspace Recovery Required")
        #expect(presentation?.detail.contains("malformed") == true)
        #expect(presentation?.detail.contains("discard the saved workspace") == true)
    }

    @Test
    func unsupportedSchemaHydrationRecoveryPresentationPreservesVersionDistinction() {
        let presentation = WorkspaceHydrationRecoveryPresentation(error: .unsupportedSchemaVersion(999))

        #expect(presentation?.title == "Workspace Recovery Required")
        #expect(presentation?.detail.contains("unsupported schema version 999") == true)
        #expect(presentation?.detail.contains("malformed") == false)
    }

    @Test
    func successfulHydrationHasNoRecoveryPresentation() {
        #expect(WorkspaceHydrationRecoveryPresentation(error: nil) == nil)
    }
}

private final class RootWorkspaceViewTestRepository: AppRepository {
    private(set) var state: WorkspaceState
    private(set) var clearCallCount = 0

    init(initialState: WorkspaceState) {
        state = initialState
    }

    func loadWorkspaceState() throws -> WorkspaceState {
        state
    }

    func saveWorkspaceState(_ state: WorkspaceState) throws {
        self.state = state
    }

    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {
        state.applyGeneratedSchedule(schedule, savedAt: savedAt)
    }

    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {
        state.applyManualSchedule(schedule, savedAt: savedAt)
    }

    func clearSchedules() throws {
        clearCallCount += 1
        state.clearSchedules()
    }
}
#endif
