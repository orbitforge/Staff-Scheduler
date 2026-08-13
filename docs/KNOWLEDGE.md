# Staff Scheduler Knowledge

## Product Facts

- The app generates native macOS dialysis staffing schedules.
- Current scheduler output covers generated schedules, manual edits, lock/unlock, reassign, swap, day/week/full regeneration, exports, and active-schedule analytics.
- Current behavior is native-first. The archived PWA is historical context, not an acceptance gate.

## Current Architecture Facts

- App launch path is `Staff_SchedulerApp` to `RootWorkspaceView`.
- `WorkspaceState` is the persisted root object and currently contains schema metadata, staff, settings, generated schedule, manual schedule, and stale-manual-schedule warning state.
- Manual schedules take precedence over generated schedules.
- Existing persistence is file-backed JSON through `FileWorkspaceStateStore` and `LocalAppRepository`.
- Schema version `1` already uses `WorkspaceSchema.migratedToCurrent()`; changing the version requires a documented migration policy and characterization tests.
- Malformed and unsupported persisted workspaces have an explicit discard/reset recovery seam, operator-facing retry/discard UI, and a mutation gate that blocks persistence changes until hydration succeeds or recovery is explicit.
- Canonical schema-v1 workspace import and export boundaries exist, and the root UI exposes hydration-gated JSON import/export actions.
- All schema-v1 decoding failures other than an unsupported schema version are normalized to `malformedPayload`, including custom ISO-date decoding failures.
- Workspace import is two-phase: the app model prepares an opaque validated candidate without mutation, and commits it only after explicit root-UI replacement confirmation.
- Workspace file actions have injectable read/destination/write seams. Picker/save cancellation is silent, export cancellation occurs before encoding, and workspace export failures use one presentation path.
- Existing scheduling services include eligibility, availability, scoring, generation, running stats, coverage validation, fairness stats, RN weekly distribution validation, and PCT fairness debug summaries.
- Historical Redo 016 is complete in commit `a9f0330`: `WorkspaceImportCandidate` exposes only the value-only `WorkspaceImportSummary` to UI code, covering staff count, generation horizon, and generated/manual schedule presence. That historical checkpoint carries the 281-test macOS validation receipt.
- Slice 018 is complete in validated runtime checkpoint `71503d51f19e1353228299e282467e95663e0faa`: the workspace import file-action and confirmation boundary was extracted without changing import behavior or user-facing copy. Focused validation passed 18 tests, full macOS validation passed 281 tests, and implementation `git diff --check` passed.
- Slice 019 is complete in validated runtime checkpoint `ba5b2c828f3590f1feba66bb640e558f2221429b`: Generate Schedule received Command-G keyboard access in `RootWorkspaceView.swift`; the existing generation action path was preserved. The change was 1 insertion and 0 deletions, with no test changes. Focused validation passed 18 tests, full macOS validation passed 281 tests, and implementation `git diff --check` passed.
- Clear Schedules currently has no explicit destructive confirmation boundary and directly performs the clear operation. Slice 019 therefore withheld a Clear Schedules keyboard shortcut; Slice 020 is the planned confirmation-boundary follow-up.

## Repository And Planning Checkpoints

- Recovery checkpoint: `58644a2`.
- Historical Redo 016 runtime checkpoint: `a9f0330`, the completed Redo 016 commit with the 281-test macOS validation receipt.
- Historical Redo 017 continuity checkpoint: `ea20f81`, the documentation-only reconciliation based on `a9f0330`.
- Slice 018 validated runtime checkpoint: `71503d51f19e1353228299e282467e95663e0faa`, implemented on historical branch `redo/018-workspace-import-flow-boundary`.
- Slice 019 validated runtime checkpoint: `ba5b2c828f3590f1feba66bb640e558f2221429b`, implemented on branch `slice/019-primary-action-keyboard-access`; parent closeout checkpoint `344f364a100eee5119f695d116aa199e26459dfa`.
- Slice 020 is the next planned implementation target: Clear Schedules Destructive Confirmation. It has no implementation checkpoint yet.
- Preserve Redo 016, Redo 017, and Redo 018 as historical names. Current and future work uses plain `Slice` naming and normally uses `slice/...` implementation branches.
- Branch tip, HEAD, and worktree status are point-in-time repository facts; future workers must inspect them before acting rather than treating the runtime baseline as the planning checkpoint.

## Scheduling Policy Facts

- Hard constraints include role match, qualification, one shift per person per day, lock validity, and normal PTO/blocked-day availability.
- Requested date-to-work overrides recurring blocked weekday, but not normal PTO.
- PCT opener/closer eligibility is based on `Staff.canOpen` and `Staff.canClose`.
- Full schedule generation uses Saturday-first behavior, bounded RN weekly validation retries, PCT balancing, and weekend smoothing.
- Manual edits currently validate before mutation and create or preserve a manual schedule override.

## Redo Boundary Facts

- The current app is the regression oracle.
- New redo work should introduce explicit boundaries: schedule engine, workspace repository/store, app state, schedule editing service, projection service, export formatting, and focused SwiftUI views.
- Do not bump persistence schema without migration tests and a documented migration policy.
- Keep workspace file decoding, staged import preparation/commit, confirmation, and root file-panel behavior behind explicit testable boundaries.
- Historical July 22 reconciliation evidence recorded a 279-test macOS suite with zero failures or skips, plus diff whitespace validation, project plist lint, and conflict-marker search.
- Historical July 22 worktree state was intentionally dirty across prior slices. That state is not the current baseline; future work must preserve one bounded concern and no unrelated paths per slice.
