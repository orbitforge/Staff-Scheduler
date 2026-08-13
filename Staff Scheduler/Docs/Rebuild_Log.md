# Rebuild Log

Last updated: July 22, 2026 (Final Reconciliation Slice)

## Current Baseline

- App launch path is the native SwiftUI workspace rooted at `RootWorkspaceView`.
- Domain and scheduling foundations are in place, including date math, staffing models, generation rules, fairness stats inputs, and coverage validation inputs.
- App/core orchestration is established through `ScheduleWorkspaceCoordinator`, `WorkspaceState`, and `StaffSchedulerAppModel`.
- File-backed persistence now stores full editable workspace state, including staff, settings, generated schedule, manual schedule overrides, and stale-manual-schedule warning state.
- Native UI supports hydration, schedule generation, schedule export, human-readable print/share preview, schedule clearing, staff editing, staff PTO and rule/preference editing, settings editing, assignment mutation, lock/unlock, swap/reassign, day/week/full regeneration actions, a compact active-schedule schedule-quality panel for shortages/attention/fairness, and a narrower scrollable native staff editor layout for long PTO/preference/rule lists.
- Schedule-day assignment rows now surface edit, reassign, and swap menus directly in the row, with move counts visible up front and invalid move alerts using human-readable validation reasons.
- Day-card assignment ordering is now RN-first and stable, and the schedule view adds a read-only people-centric horizontal grid for scanning each staff member across the full schedule window.
- The new people grid highlights PCT openers in green, PCT closers in orange, request-off/PTO days as bold `RO`, and requested work days with a distinct blue accent.
- Active schedule export uses deterministic CSV and human-readable text payloads. Canonical schema-v1 workspace import/export data boundaries and hydration-gated root JSON file actions are also present.
- Workspace decoding now maps all non-schema decoding failures, including invalid ISO dates, to the malformed-payload category while preserving unsupported-version errors.
- Workspace export chooses a destination before encoding, treats cancellation as a no-op, and maps failures through one workspace-export presentation.
- Workspace import now prepares an opaque candidate without persistence or mutation, asks for explicit replacement confirmation, and commits only after confirmation; picker and confirmation cancellation are silent.
- Final reconciliation confirms the source/test baseline and records that the next genuinely unimplemented feature is a safe validated-candidate summary in the replacement confirmation.
- Active-schedule analytics are shaped through `ActiveScheduleAnalyticsService`, delegated by `StaffSchedulerAppModel`, and surfaced in `RootWorkspaceView`.
- Workspace schema version `1` already has an explicit `WorkspaceSchema.migratedToCurrent()` hook. Future migration policy and version changes remain separate from the current baseline.
- Malformed and unsupported workspace payloads have a tested discard/reset recovery seam, operator-facing retry/discard UI, and persistence mutation gating while hydration remains unresolved.
- Opener/closer slot semantics are now active in generated assignments and manual assignment validation, so `canOpen`, `canClose`, and requested open/close day preferences participate in real slot selection.
- Weekly target/cap parity is now partially restored: RN scoring penalizes assignments above 3 shifts/week, and PCT generation/manual-validation now respect 3-vs-4-day weekly targets plus the no-extra hard cap with requested-day override.
- RN weekly distribution parity is now partially restored at the full-schedule generation layer: schedules are rejected when a week leaves one RN above 3 shifts while another RN is below 3, and full-block generation retries within a bounded attempt limit before accepting the latest result.
- Saturday-first ordering is now part of full-block generation, and the generator performs a bounded second PCT balancing pass to improve under-target coverage without changing persistence or UI contracts.
- Weekend smoothing now runs as a bounded post-generation refinement for Saturday-working PCTs, preferring Sun+Mon off first and falling back to Sat+Sun off when that is the only legal improvement.
- Xcode test validation is green as of June 30, 2026 when run outside the Codex sandbox with `/tmp` DerivedData.

## Recent Cleanup Slice (May 2026)

- Removed stale `remix_-dialysis-scheduler-x` references from [`Staff Scheduler.xcodeproj/project.pbxproj`].
- Normalized `DayAssignmentGeneratorWeekendSmoothingTests` into the active in-tree test location under `Staff Scheduler/Staff SchedulerTests/...`.
- Removed the outdated duplicate root-level weekend-smoothing test copy and kept the project target bound to the in-tree test file.
- `xcodebuild build-for-testing` succeeded after project-file/test-placement normalization.

## Deviations From The Earlier Plan

- The project is further along than the earlier implementation plan indicated.
- Editable workspace state has already been widened and persisted.
- Manual assignment mutation and regeneration flows are already implemented and test-backed.
- Coverage/fairness analytics are now surfaced through the dedicated service boundary and active workspace UI, including a shortage-first operator attention panel.

## Remaining Work

- Stage the full redo behind the current app, using the current implementation as the regression oracle until replacement parity is proven.
- Follow the slice-driven workflow in root `AGENTS.md` and `docs/NEXT_SLICE.md`.
- Preserve stale-manual-schedule warning behavior while future refactors touch staff/settings mutation paths.
- Expand the current analytics surface if operators need deeper drill-downs or additional fairness diagnostics.
- Improve operator-facing alerting further if current shortage/risky-day summaries are not sufficient.
- Define migration policy for a future schema version without changing version `1` prematurely.
- Improve destructive import confirmation usability by showing a safe summary of the validated candidate without exposing decoded workspace state to the UI.
- Continue release hardening work (accessibility, performance, and final QA passes).

## Test/Validation Notes

- `StaffSchedulerAppModelTests` covers hydration, generation, workspace editing, staff PTO/rule/preference edits, manual schedule precedence, swap/reassign behavior, regeneration flows, active-schedule analytics projection, the operator attention panel shape/order, RN-first day-card shaping, person-grid row/cell shaping, and deterministic active-schedule CSV and human-readable export shaping.
- Persistence tests cover repository and file-store round trips for editable workspace state, staff PTO/preference fields, and manual schedule mutations.
- Scheduling rule tests now cover RN weekly over-target scoring, PCT 3-vs-4-day target preference, PCT no-extra over-target scoring pressure, and PCT hard-cap eligibility with requested-day override.
- Generation tests now cover Saturday-first block ordering, PCT balancing shortfall improvement, RN weekly distribution validation, and bounded retry behavior for full schedule generation.
- Build verification succeeded in this cleanup slice on May 26, 2026, with `xcodebuild -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 build-for-testing`.
- Historical note: a prior full suite run passed with 171 tests after people-grid and RN-first day-card updates.
- Current note (July 22, 2026): focused persistence/app-model/root-UI validation passed 126 tests, and the prescribed full macOS `xcodebuild test` command passed 279 tests with zero failures or skips. `git diff --check` and `plutil -lint` also passed. The worktree still contains independent uncommitted slices and is not one commit-ready unit.
- Final reconciliation note: conflict-marker search returned no merge markers. The historical stack contains broad migration/checkpoint commits, so bounded-concern commit compliance is a forward rule, not a claim about every historical commit.
