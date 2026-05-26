# Rebuild Log

Last updated: May 26, 2026

## Current Baseline

- App launch path is the native SwiftUI workspace rooted at `RootWorkspaceView`.
- Domain and scheduling foundations are in place, including date math, staffing models, generation rules, fairness stats inputs, and coverage validation inputs.
- App/core orchestration is established through `ScheduleWorkspaceCoordinator`, `WorkspaceState`, and `StaffSchedulerAppModel`.
- File-backed persistence now stores full editable workspace state, including staff, settings, generated schedule, and manual schedule overrides.
- Native UI supports hydration, schedule generation, schedule export, human-readable print/share preview, schedule clearing, staff editing, staff PTO and rule/preference editing, settings editing, assignment mutation, lock/unlock, swap/reassign, day/week/full regeneration actions, a compact active-schedule schedule-quality panel for shortages/attention/fairness, and a narrower scrollable native staff editor layout for long PTO/preference/rule lists.
- Schedule-day assignment rows now surface edit, reassign, and swap menus directly in the row, with move counts visible up front and invalid move alerts using human-readable validation reasons.
- Day-card assignment ordering is now RN-first and stable, and the schedule view adds a read-only people-centric horizontal grid for scanning each staff member across the full schedule window.
- The new people grid highlights PCT openers in green, PCT closers in orange, request-off/PTO days as bold `RO`, and requested work days with a distinct blue accent.
- Active schedule export now uses deterministic CSV and human-readable text payloads shaped in the app-model layer and scoped to the current active generated/manual-effective schedule.
- Opener/closer slot semantics are now active in generated assignments and manual assignment validation, so `canOpen`, `canClose`, and requested open/close day preferences participate in real slot selection.
- Weekly target/cap parity is now partially restored: RN scoring penalizes assignments above 3 shifts/week, and PCT generation/manual-validation now respect 3-vs-4-day weekly targets plus the no-extra hard cap with requested-day override.
- RN weekly distribution parity is now partially restored at the full-schedule generation layer: schedules are rejected when a week leaves one RN above 3 shifts while another RN is below 3, and full-block generation retries within a bounded attempt limit before accepting the latest result.
- Saturday-first ordering is now part of full-block generation, and the generator performs a bounded second PCT balancing pass to improve under-target coverage without changing persistence or UI contracts.
- Weekend smoothing now runs as a bounded post-generation refinement for Saturday-working PCTs, preferring Sun+Mon off first and falling back to Sat+Sun off when that is the only legal improvement.
- Xcode `build-for-testing` verification is green as of May 26, 2026.

## Recent Cleanup Slice (May 2026)

- Removed stale `remix_-dialysis-scheduler-x` references from [`Staff Scheduler.xcodeproj/project.pbxproj`].
- Normalized `DayAssignmentGeneratorWeekendSmoothingTests` into the active in-tree test location under `Staff Scheduler/Staff SchedulerTests/...`.
- Removed the outdated duplicate root-level weekend-smoothing test copy and kept the project target bound to the in-tree test file.
- `xcodebuild build-for-testing` succeeded after project-file/test-placement normalization.

## Deviations From The Earlier Plan

- The project is further along than the earlier implementation plan indicated.
- Editable workspace state has already been widened and persisted.
- Manual assignment mutation and regeneration flows are already implemented and test-backed.
- Coverage/fairness analytics are now surfaced in the app model and active workspace UI, including a shortage-first operator attention panel; the remaining gaps are persistence hardening and release polish rather than basic workspace editing.

## Remaining Work

- Expand the current analytics surface if operators need deeper drill-downs or more fairness diagnostics.
- Improve operator-facing alerting further if current shortage/risky-day summaries are not sufficient.
- Add schema migration behavior and malformed-payload handling around `WorkspaceSchema`.
- Continue release hardening work (accessibility, performance, and final QA passes).

## Test/Validation Notes

- `StaffSchedulerAppModelTests` covers hydration, generation, workspace editing, staff PTO/rule/preference edits, manual schedule precedence, swap/reassign behavior, regeneration flows, active-schedule analytics projection, the operator attention panel shape/order, RN-first day-card shaping, person-grid row/cell shaping, and deterministic active-schedule CSV and human-readable export shaping.
- Persistence tests cover repository and file-store round trips for editable workspace state, staff PTO/preference fields, and manual schedule mutations.
- Scheduling rule tests now cover RN weekly over-target scoring, PCT 3-vs-4-day target preference, PCT no-extra over-target scoring pressure, and PCT hard-cap eligibility with requested-day override.
- Generation tests now cover Saturday-first block ordering, PCT balancing shortfall improvement, RN weekly distribution validation, and bounded retry behavior for full schedule generation.
- Build verification succeeded in this cleanup slice on May 26, 2026, with `xcodebuild -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 build-for-testing`.
- Historical note: a prior full suite run passed with 171 tests after people-grid and RN-first day-card updates.
- Current note (May 26, 2026): full `xcodebuild test` in this cleanup slice did not pass; two `StaffSchedulerAppModelTests` assertions failed before an index-out-of-range crash aborted the session.
