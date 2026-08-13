# Agent Next Steps

Last reconciled: August 13, 2026 (after the Slice 019 documentation closeout)

## Current Target

Slice 020 is the next planned implementation slice: Clear Schedules Destructive Confirmation. Begin with `docs/NEXT_SLICE.md`, which contains the bounded contract. Slice 020 has not been implemented; any implementation checkpoint must be verified from the actual branch and HEAD, and no future SHA should be invented.

## Repo Reality Snapshot

- Recovery checkpoint: `58644a2`.
- Slice 019 validated runtime checkpoint: `ba5b2c828f3590f1feba66bb640e558f2221429b`.
- Slice 019 implementation branch: `slice/019-primary-action-keyboard-access`.
- Slice 019 parent closeout checkpoint: `344f364a100eee5119f695d116aa199e26459dfa`.
- Slice 019 changed only `Staff Scheduler/UI/RootWorkspaceView.swift`: 1 insertion, 0 deletions, and no test changes.
- Slice 019 focused validation passed 18 tests, and full macOS validation passed 281 tests, with 0 failures and 0 skips; implementation `git diff --check` passed.
- Slice 019's exact SHA was verified remotely, exactly one commit ahead of `344f364a100eee5119f695d116aa199e26459dfa`, with exactly one changed file and exactly one insertion.
- Generate Schedule now has native macOS Command-G keyboard access through `.keyboardShortcut("g", modifiers: [.command])`; its existing `runAction { try model.generateSchedule() }` path is unchanged.
- Clear Schedules was inspected during Slice 019 and still has no explicit destructive confirmation boundary; it directly performs the clear operation. No Clear Schedules keyboard shortcut was added.
- Historical Slice 018 validated runtime checkpoint: `71503d51f19e1353228299e282467e95663e0faa`.
- Historical Redo 016 runtime checkpoint: `a9f0330`, with the 281-test macOS validation receipt.
- Historical Redo 017 continuity checkpoint: `ea20f81`, a documentation-only reconciliation based on `a9f0330`.
- Preserve Redo 016, Redo 017, and Redo 018 as historical names. Current and future work uses plain `Slice` naming and normally uses `slice/...` implementation branches.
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

## Slice 020 Contract

- Add an explicit destructive confirmation boundary before Clear Schedules performs the existing clear operation.
- Cancellation must leave schedules unchanged.
- Confirmation must invoke the existing clear operation exactly once.
- Preserve current Clear Schedules enable/disable behavior.
- Preserve the existing clear operation after confirmation.
- Preserve current scheduling and persistence semantics.
- Do not add a Clear Schedules keyboard shortcut in Slice 020.
- Do not add import/export shortcuts.
- Do not perform broad accessibility cleanup.
- Do not refactor `RootWorkspaceView` merely because it is large.
- Implementation should contain code and directly necessary tests only.
- Slice 020 documentation closeout is separate and follows the real implementation checkpoint.

## Blockers

- No Slice 019 implementation or validation blocker remains.
- Slice 020 is not implemented; its checkpoint and validation status must be determined from the actual branch, HEAD, source, and tests after implementation.
- The existing Clear Schedules action lacks the confirmation boundary required by the Slice 020 contract; this is the planned implementation target, not an accepted runtime change yet.

## Allowed Work

- For Slice 020, limit code changes and tests to the directly necessary Clear Schedules confirmation behavior.
- Preserve the current native Swift/SwiftUI app as the regression oracle.
- Preserve existing Clear Schedules enable/disable behavior, the clear operation, scheduling semantics, and persistence semantics.

## Scope Boundaries

- Slice 020 implementation is limited to the contract above: in-scope code and directly necessary tests only.
- Implementation workers may inspect source, edit in-scope code, and validate locally. They stop before commit or push unless separately authorized.
- Do not broaden Slice 020 into Clear Schedules keyboard shortcuts, import/export shortcuts, broad accessibility cleanup, `RootWorkspaceView` decomposition, unrelated scheduler/recovery/persistence/schema changes, or external dependencies.

## Validation Guidance

For the Slice 020 implementation, use:

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

Also run directly related focused tests, `git diff --check`, and an implementation path-scope check before checkpointing. The later Slice 020 documentation closeout is separate and must record the real implementation SHA and validation receipts after its implementation checkpoint exists. Documentation-only changes do not require Xcode validation unless their active contract explicitly requires runtime validation.

## Handoff Expectations

Future slice reports must state the exact slice implemented, files changed, validation run, preserved pre-existing dirty files, blockers, and the next bounded target. Documentation closeout must remain separate from implementation and must not invent a future checkpoint SHA.
