# Agent Next Steps

Last reconciled: August 13, 2026 (after the Slice 018 documentation closeout)

## Current Target

Slice 019 is the next planned implementation slice: Primary Schedule Action Keyboard Access. Begin with `docs/NEXT_SLICE.md`, which contains the bounded contract. Any Slice 019 implementation checkpoint must be verified from the actual branch and HEAD; do not invent one.

## Repo Reality Snapshot

- Recovery checkpoint: `58644a2`.
- Slice 018 validated runtime checkpoint: `71503d51f19e1353228299e282467e95663e0faa`.
- Slice 018 implementation branch: `redo/018-workspace-import-flow-boundary` (historical branch name).
- Historical Redo 016 runtime checkpoint: `a9f0330`, with the 281-test macOS validation receipt.
- Historical Redo 017 continuity checkpoint: `ea20f81`, a documentation-only reconciliation based on `a9f0330`.
- Slice 018 focused validation passed 18 tests, and full macOS validation passed 281 tests, with 0 failures and 0 skips; implementation `git diff --check` passed.
- Preserve Redo 016, Redo 017, and Redo 018 as historical names. Beginning with the next implementation work, use `Slice 019` naming rather than extending the historical `Redo` prefix, and normally use `slice/...` implementation branches.
- Inspect the actual branch tip, HEAD, and worktree status before each future slice; do not infer point-in-time facts from this handoff.
- Historical migration baseline `c4d9f54` predates the recovery checkpoint and is not the validated runtime checkpoint for this redo.
- The current app entry is `Staff_SchedulerApp` launching `RootWorkspaceView`.
- `Staff Scheduler.xcodeproj/project.pbxproj` exists, is non-empty, passes `plutil -lint`, and lists the `Staff Scheduler` scheme.
- The app and test targets use file-system-synchronized groups rooted at `Staff Scheduler` and `Staff Scheduler/Staff SchedulerTests`.
- Persisted `WorkspaceState` includes schema metadata, staff, settings, generated schedule, manual schedule, and stale-manual-schedule warning state.
- App-model entry points cover staff/settings editing, manual assignment mutation, clear, lock, unlock, reassign, swap, day regeneration, week regeneration, and full regeneration.
- `FairnessStatsCalculator`, `CoverageValidator`, and `ActiveScheduleAnalyticsService` provide the current analytics foundations and projections.
- Persistence includes schema version `1`, the `WorkspaceSchema.migratedToCurrent()` hook, malformed/unsupported error categories, discard/reset recovery, hydration mutation gating, and canonical schema-v1 workspace import/export.
- Import prepares an opaque candidate without mutation, exposes only `WorkspaceImportSummary` to the confirmation UI, and commits only after explicit confirmation. Picker and confirmation cancellation remain silent.
- Historical July 22 evidence recorded 279 tests with zero failures or skips and a deliberately dirty multi-slice worktree. That historical state must not be used as the current baseline.
- Historical commit-stack review remains valid: `a29a2d5`, `b9d2405`, and `96c392f` were reasonably focused, while `5f306db` and `c4d9f54` were broad migration/checkpoint commits. Future slices must preserve bounded paths.

## Slice 019 Contract

- Add appropriate keyboard access for Generate Schedule.
- Inspect the existing Clear Schedules destructive flow before assigning any keyboard shortcut.
- Add keyboard access for Clear Schedules only if the current confirmation and safety behavior makes that safe without broadening the slice.
- Preserve all existing generation, clear, enable/disable, confirmation, persistence, and scheduling behavior.
- Do not include Import Workspace or Export Workspace keyboard work.
- Do not include broad accessibility cleanup.
- Do not refactor `RootWorkspaceView` merely because it is large.
- Implementation should contain code and directly necessary tests only.
- Documentation closeout is separate and follows the implementation checkpoint.

## Blockers

- No Slice 018 implementation or validation blocker remains.
- The Slice 018 closeout was documentation-only; runtime, schema, scheduling, persistence, import/export, and accessibility-cleanup changes remain outside that closeout.
- Slice 019 implementation and validation status must be determined from the actual branch, HEAD, worktree, source, and tests.

## Allowed Work

- Keep planning docs aligned with actual source, tests, branch topology, and checkpoint evidence.
- For Slice 019, limit code changes and tests to the directly necessary Generate Schedule and, if safe, Clear Schedules keyboard-access behavior.
- Preserve the current native Swift/SwiftUI app as the regression oracle.
- Preserve existing generation, destructive confirmation, enable/disable, persistence, and scheduling behavior.

## Scope Boundaries

- Slice 019 implementation is limited to the contract above: in-scope code and directly necessary tests only.
- Implementation workers may inspect source, edit in-scope code, and validate locally. They stop before commit or push unless separately authorized.
- Do not broaden Slice 019 into import/export shortcuts, broad accessibility cleanup, `RootWorkspaceView` decomposition, unrelated scheduler/recovery/persistence/schema changes, or external dependencies.
- Preserve the current native Swift/SwiftUI app as the regression oracle and preserve existing generation, destructive confirmation, enable/disable, persistence, and scheduling behavior.

## Validation Guidance

For the Slice 019 implementation, use:

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

Also run directly related focused tests, `git diff --check`, and an implementation path-scope check before checkpointing. The later documentation closeout is separate and must record the real implementation SHA and validation receipts after its implementation checkpoint exists. Documentation-only changes do not require Xcode validation unless their active contract explicitly requires runtime validation.

## Handoff Expectations

Future slice reports must state the exact slice implemented, files changed, validation run, preserved pre-existing dirty files, blockers, and the next bounded target. Documentation closeout must remain separate from implementation and must not invent a future checkpoint SHA.
