# Next Slice

## Reconciled Baseline And Planning Checkpoint

The 2026-08-13 reconciliation records these durable repository facts:

- Recovery checkpoint: `58644a2`.
- Last validated runtime implementation baseline: `a9f0330`, the completed Redo 016 commit with the 281-test macOS validation receipt.
- `redo/017-continuity-reconciliation` is based on `a9f0330` and changes documentation only. Once Redo 017 is committed, its commit is the continuity/planning checkpoint for this reconciliation; `a9f0330` remains the last validated runtime implementation baseline covered by the receipt.
- Future workers must inspect the actual branch tip, HEAD, and worktree status before starting Redo 018; the planning checkpoint and runtime baseline are distinct concepts.

Historical context: the July 22 reconciliation recorded 279 tests and an intentionally dirty worktree. Those facts describe that earlier checkpoint and are not the current baseline.

## Active Slice: Redo 018 - Workspace Import Flow Boundary Extraction

Status: recommended and planned; Redo 016 is complete, and Redo 017 is a documentation-only reconciliation.

Recommended execution model: `gpt-5.6-sol` with `high` reasoning.

## Rationale

The validated import summary now has a safe value-only contract, but the file-selection, confirmation, and presentation helpers remain co-located in the already-large `RootWorkspaceView`. Extracting that narrow flow boundary is the smallest architecture improvement that follows the current risks while preserving the recovery and import behavior just validated.

## Goal

Move the workspace import file-action and confirmation value types behind a focused UI boundary without changing the opaque candidate, summary-only presentation, hydration gate, error mapping, cancellation behavior, or commit semantics.

## Allowed Files

- `Staff Scheduler/UI/WorkspaceImportFlow.swift` (new)
- `Staff Scheduler/UI/RootWorkspaceView.swift`
- `Staff Scheduler/Staff SchedulerTests/UI/RootWorkspaceViewTests.swift`
- `docs/NEXT_SLICE.md`

## Required Behavior

- Extract the workspace import presentation, file-action, confirmation, and confirmation-action helpers from `RootWorkspaceView.swift` into the new focused file.
- Keep `WorkspaceImportCandidate.workspaceState` opaque to UI code; the confirmation continues to consume only `WorkspaceImportSummary`.
- Preserve hydration-gated import availability, silent picker and confirmation cancellation, distinct malformed/unsupported errors, and exactly-once commit behavior.
- Do not change schema, persistence, scheduling, export, recovery, or user-facing import copy.

## Required Tests

- Existing root-workspace import tests remain green after the extraction.
- Focused coverage continues to prove picker cancellation, empty selection, malformed/unsupported mapping, summary-only confirmation detail, confirmation cancellation, and exactly-once confirmation acceptance.

## Validation

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

Also run `git diff --check` and confirm that only the listed slice files changed before handoff.

## Handoff Report

- Report the extracted import boundary and focused test evidence.
- List files changed and validation results.
- Preserve the current native app as the regression oracle; do not stage or commit without explicit authorization.
