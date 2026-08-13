import Foundation

enum WorkspaceImportPresentationResult: Equatable, Sendable {
    case imported
    case malformedPayload
    case unsupportedSchemaVersion(Int)
}

struct WorkspaceImportPresentation: Identifiable, Equatable, Sendable {
    let result: WorkspaceImportPresentationResult

    var id: String {
        switch result {
        case .imported:
            return "imported"
        case .malformedPayload:
            return "malformed-payload"
        case .unsupportedSchemaVersion(let version):
            return "unsupported-schema-" + String(version)
        }
    }

    var title: String {
        switch result {
        case .imported:
            return "Workspace Imported"
        case .malformedPayload, .unsupportedSchemaVersion:
            return "Workspace Import Failed"
        }
    }

    var detail: String {
        switch result {
        case .imported:
            return "The validated workspace replaced the current workspace."
        case .malformedPayload:
            return "The selected workspace file is malformed. The current workspace was not changed."
        case .unsupportedSchemaVersion(let version):
            return "The selected workspace uses unsupported schema version " + String(version) + ". The current workspace was not changed."
        }
    }
}

enum WorkspaceImportActionState: Equatable, Sendable {
    case available
    case unavailable

    init(isHydrated: Bool, hydrationError: WorkspaceHydrationError?) {
        self = isHydrated && hydrationError == nil ? .available : .unavailable
    }

    var isEnabled: Bool {
        self == .available
    }
}

enum WorkspaceImportFileActionResult {
    case cancelled
    case prepared(WorkspaceImportCandidate)
    case malformedPayload
    case unsupportedSchemaVersion(Int)
    case failed(String)
}

struct WorkspaceImportFileAction {
    let readData: (URL) throws -> Data

    func prepare(
        selection: Result<[URL], Error>,
        prepareCandidate: (Data) throws -> WorkspaceImportCandidate
    ) -> WorkspaceImportFileActionResult {
        switch selection {
        case .failure(let error):
            if Self.isUserCancellation(error) {
                return .cancelled
            }
            return .failed(error.localizedDescription)
        case .success(let urls):
            guard let url = urls.first else {
                return .cancelled
            }

            do {
                return .prepared(try prepareCandidate(readData(url)))
            } catch WorkspaceStateStoreLoadError.malformedPayload {
                return .malformedPayload
            } catch WorkspaceStateStoreLoadError.unsupportedSchemaVersion(let version) {
                return .unsupportedSchemaVersion(version)
            } catch {
                return .failed(error.localizedDescription)
            }
        }
    }

    static func live() -> WorkspaceImportFileAction {
        WorkspaceImportFileAction { url in
            let didStartSecurityScopedAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartSecurityScopedAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            return try Data(contentsOf: url)
        }
    }

    private static func isUserCancellation(_ error: Error) -> Bool {
        let cocoaError = error as NSError
        return cocoaError.domain == NSCocoaErrorDomain
            && cocoaError.code == CocoaError.Code.userCancelled.rawValue
    }
}

struct WorkspaceImportConfirmation: Identifiable {
    fileprivate let candidate: WorkspaceImportCandidate
    let summary: WorkspaceImportSummary

    init(candidate: WorkspaceImportCandidate) {
        self.candidate = candidate
        summary = candidate.summary
    }

    var id: String { "workspace-import-replacement" }
    let title = "Replace Current Workspace?"

    var detail: String {
        Self.detail(for: summary)
    }

    static func detail(for summary: WorkspaceImportSummary) -> String {
        let staffDescription = summary.staffCount == 1
            ? "1 staff member"
            : "\(summary.staffCount) staff members"
        let generatedScheduleDescription = summary.hasGeneratedSchedule ? "present" : "not present"
        let manualScheduleDescription = summary.hasManualSchedule ? "present" : "not present"

        return "The selected file is valid and contains \(staffDescription), a \(summary.generationWeekCount)-week generation horizon, generated schedule: \(generatedScheduleDescription), and manual schedule: \(manualScheduleDescription). Replacing the workspace will overwrite the current staff, settings, and saved schedules."
    }
}

enum WorkspaceImportConfirmationDecision: Equatable, Sendable {
    case confirm
    case cancel
}

enum WorkspaceImportConfirmationActionResult: Equatable, Sendable {
    case cancelled
    case imported
    case failed(String)
}

struct WorkspaceImportConfirmationAction {
    func perform(
        confirmation: WorkspaceImportConfirmation,
        decision: WorkspaceImportConfirmationDecision,
        commit: (WorkspaceImportCandidate) throws -> Void
    ) -> WorkspaceImportConfirmationActionResult {
        perform(decision: decision) {
            try commit(confirmation.candidate)
        }
    }

    func perform(
        decision: WorkspaceImportConfirmationDecision,
        commit: () throws -> Void
    ) -> WorkspaceImportConfirmationActionResult {
        guard decision == .confirm else {
            return .cancelled
        }

        do {
            try commit()
            return .imported
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
