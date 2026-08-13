# Agent Next Steps

Last reconciled: August 13, 2026 (Redo 017 Post-Recovery Continuity Reconciliation)

## Current Target

Redo 018 is the active planned implementation slice. Begin with `docs/NEXT_SLICE.md`, which scopes the bounded workspace import flow boundary extraction.

## Repo Reality Snapshot

- Recovery checkpoint: `58644a2`.
- Last validated runtime implementation baseline: `a9f0330`, the completed Redo 016 commit covered by the 281-test macOS validation receipt.
- `redo/017-continuity-reconciliation` is based on `a9f0330` and changes documentation only. Once Redo 017 is committed, its commit is the continuity/planning checkpoint for this reconciliation; `a9f0330` remains the last validated runtime implementation baseline.
- Inspect the actual branch tip, HEAD, and worktree status before each future slice; do not infer those point-in-time facts from this handoff.
- Historical migration baseline `c4d9f54` predates the recovery checkpoint and is not the validated runtime baseline for this redo.
- The current app entry is `Staff_SchedulerApp` launching `RootWorkspaceView`.
- `Staff Scheduler.xcodeproj/project.pbxproj` exists, is non-empty, passes `plutil -lint`, and lists the `Staff Scheduler` scheme.
- The app and test targets use file-system-synchronized groups rooted at `Staff Scheduler` and `Staff Scheduler/Staff SchedulerTests`.
- Persisted `WorkspaceState` includes schema metadata, staff, settings, generated schedule, manual schedule, and stale-manual-schedule warning state.
- App-model entry points cover staff/settings editing, manual assignment mutation, clear, lock, unlock, reassign, swap, day regeneration, week regeneration, and full regeneration.
- `FairnessStatsCalculator`, `CoverageValidator`, and `ActiveScheduleAnalyticsService` provide the current analytics foundations and projections.
- Persistence includes schema version `1`, the `WorkspaceSchema.migratedToCurrent()` hook, malformed/unsupported error categories, discard/reset recovery, hydration mutation gating, and canonical schema-v1 workspace import/export.
- Import prepares an opaque candidate without mutation, exposes only `WorkspaceImportSummary` to the confirmation UI, and commits only after explicit confirmation. Picker and confirmation cancellation remain silent.
- The completed Redo 016 validation recorded 281 passing macOS tests. Redo 017 does not rerun the executable suite because it changes documentation only.
- Historical July 22 evidence recorded 279 tests with zero failures or skips and a deliberately dirty multi-slice worktree. That historical state must not be used as the current baseline.
- Historical commit-stack review remains valid: `a29a2d5`, `b9d2405`, and `96c392f` were reasonably focused, while `5f306db` and `c4d9f54` were broad migration/checkpoint commits. Future slices must preserve bounded paths.

## Blockers

- No current Xcode project integrity blocker is recorded.
- No Redo 016 implementation or validation blocker remains.
- No runtime, schema, scheduling, or persistence change is authorized in this documentation-only reconciliation.
- Redo 017 is a documentation-only continuity reconciliation; its eventual commit records planning continuity without changing the validated runtime baseline.

## Allowed Work

- Keep planning docs aligned with actual source, tests, branch topology, and checkpoint evidence.
- Use `docs/NEXT_SLICE.md` as the active implementation contract.
- For Redo 018, limit edits to the files listed in that contract.
- Preserve the current native Swift/SwiftUI app as the regression oracle.
- Preserve architecture boundaries: Domain is pure models, Scheduling owns engine/rules/actions/analytics, AppCore owns orchestration/state, Persistence owns file-backed repository/schema, and UI stays behind the SwiftUI/app-model boundary.

## Forbidden Work

- Do not implement scheduler, recovery, persistence, schema, or export behavior during Redo 017.
- Do not silently rewrite code to match stale docs or docs to describe broken code.
- Do not delete source files unless target inactivity is proven and reported.
- Do not add external dependencies in redo foundation slices.
- Do not change persistence schema without migration tests and a documented decision.
- Require explicit authorization before staging, committing, or pushing any future slice.

## Validation Required

For this Redo 017 documentation-only reconciliation:

- Run `git diff --check`.
- Confirm only the five allowed documentation paths changed.
- Grep the allowed documentation paths for stale current-state phrases, including the old cleanup branch, intentional dirtiness, Redo 016 pending language, and the 279-test current baseline. Historical references are retained only when explicitly labeled historical.
- Do not rerun the full Xcode suite.

For a future Redo 018 code slice, use:

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

## Required Report Format

Future reconciliation or slice handoffs must report:

1. Current Branch / Commit
2. Git Status
3. Docs Read
4. Repo Reality vs Docs
5. Xcode Project Integrity
6. Build/Test Results
7. Files Changed
8. Blockers
9. Recommended Next Slice
10. Exact Suggested Next Codex Prompt
