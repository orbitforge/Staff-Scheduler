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
- The final reconciliation audit passed the full 279-test macOS suite, diff whitespace validation, project plist lint, and conflict-marker search. The next unimplemented feature is the safe candidate summary in the import confirmation.
- The current worktree is intentionally dirty across prior slices. Historical migration/checkpoint commits are broad; future work must preserve one bounded concern and no unrelated paths per slice.
