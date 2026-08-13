# Agent Next Steps

Last reconciled: July 22, 2026 (Final Reconciliation Slice)

## Current Target

The cumulative Slice 1-11 repair sequence and final reconciliation audit are complete and green. The next worker should begin with `docs/NEXT_SLICE.md`, which scopes the next genuinely unimplemented feature: a safe summary in the validated import confirmation.

## Repo Reality Snapshot

- Branch: `cleanup-checkpoint-2026-05-26`
- Current app entry: `Staff_SchedulerApp` launches `RootWorkspaceView`.
- Xcode project: `Staff Scheduler.xcodeproj/project.pbxproj` exists, is non-empty, passes `plutil -lint`, and lists the `Staff Scheduler` scheme.
- Target shape: the app and test targets use file-system-synchronized groups rooted at `Staff Scheduler` and `Staff Scheduler/Staff SchedulerTests`.
- Template leftovers checked in this reconciliation: no `ContentView.swift`, `Persistence.swift`, `.xcdatamodeld`, `Item.swift`, duplicate app entry, or Core Data leftovers were found.
- Current implementation includes persisted `WorkspaceState` with schema metadata, staff, settings, generated schedule, manual schedule, and stale-manual-schedule warning state.
- Current implementation includes app-model entry points for staff editing, settings editing, manual assignment mutation, clear, lock, unlock, reassign, swap, day regeneration, week regeneration, and full regeneration.
- Current implementation includes `FairnessStatsCalculator`, `CoverageValidator`, `ActiveScheduleAnalyticsService`, active-schedule analytics projection in `StaffSchedulerAppModel`, and analytics UI in `RootWorkspaceView`.
- Current implementation includes active-schedule CSV/human-readable export plus canonical schema-v1 workspace import/export data boundaries.
- Current persistence includes schema version `1`, the `WorkspaceSchema.migratedToCurrent()` hook, malformed/unsupported error categories, and an explicit discard/reset recovery seam with focused tests.
- `StaffSchedulerAppModel` blocks persistence mutation before hydration or while recovery is unresolved; `RootWorkspaceView` exposes retry/discard recovery and hydration-gated workspace JSON import/export actions.
- Workspace decoding normalizes custom date failures as malformed while preserving unsupported schema errors; tests prove failed imports preserve existing state.
- Import now prepares an opaque candidate without mutation and commits only after explicit confirmation. Picker cancellation is silent, and export cancellation/failure use deterministic injected action seams without competing alerts.
- The July 22 cumulative run passed 279 tests with zero failures or skips; focused persistence/app-model/root-UI validation passed 126 tests.
- The worktree remains intentionally dirty across several independent slices; do not treat it as one commit-ready change set.
- The historical commit stack was audited. `a29a2d5`, `b9d2405`, and `96c392f` are reasonably focused historical changes; `5f306db` and `c4d9f54` are broad migration/checkpoint commits with mixed paths. Do not claim that every historical commit is a single bounded concern.

## Blockers

- No Xcode project integrity blocker was found.
- Build is green for the app target.
- The repo has pre-existing dirty files. Do not treat the current worktree as a clean baseline.
- No repair blocker remains for the Slice 1-11 workspace file workflows.
- Final reconciliation validation passed: 279 tests, `git diff --check`, project plist lint, and conflict-marker search.

## Allowed Work

- Keep planning docs aligned with actual source and tests before changing behavior.
- Keep using `docs/NEXT_SLICE.md` as the active implementation contract once docs truth is reconciled.
- If executing the active slice, limit edits to the files listed in `docs/NEXT_SLICE.md`.
- Preserve the current native Swift/SwiftUI app as the regression oracle.
- Preserve architecture boundaries: Domain is pure models, Scheduling owns engine/rules/actions/analytics, AppCore owns orchestration/state, Persistence owns file-backed repository/schema, and UI stays behind the SwiftUI/app-model boundary.

## Forbidden Work

- Do not implement new scheduler features during reconciliation work.
- Do not silently rewrite code to match stale docs.
- Do not silently rewrite docs to match broken code.
- Do not delete source files unless target inactivity is proven and reported.
- Do not add external dependencies in redo foundation slices.
- Do not change persistence schema without migration tests and a documented decision.
- Do not commit unless explicitly instructed.

## Validation Required

Use this validation for code/project slices:

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

For repo-integrity checks, this build command passed during reconciliation:

```sh
xcodebuild -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination 'platform=macOS' -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO build
```

Sandboxed Xcode may emit CoreSimulator and DerivedData permission warnings. Retry outside the sandbox before classifying those warnings as project failures.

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
