# Next Slice

## Active Slice: Redo 016 - Validated Import Confirmation Summary

Status: implemented and validated on 2026-08-13; no subsequent slice was selected in this handoff.

Recommended execution model: `gpt-5.6-sol` with `high` reasoning.

## Goal

Help the operator identify a validated workspace before destructive replacement by showing a safe, immutable candidate summary in the confirmation UI without exposing decoded workspace state to the UI.

## Allowed Files

- `Staff Scheduler/AppModel/StaffSchedulerAppModel.swift`
- `Staff Scheduler/Staff SchedulerTests/AppModel/StaffSchedulerAppModelTests.swift`
- `Staff Scheduler/UI/RootWorkspaceView.swift`
- `Staff Scheduler/Staff SchedulerTests/UI/RootWorkspaceViewTests.swift`
- `docs/NEXT_SLICE.md`

## Required Behavior

- Add a value-only summary to `WorkspaceImportCandidate` containing staff count, generation week count, and generated/manual schedule presence.
- Keep the candidate workspace state opaque and preserve prepare-without-mutation behavior.
- Show the summary in the replacement confirmation detail so the selected workspace is identifiable before confirmation.
- Preserve silent picker and confirmation cancellation, distinct malformed/unsupported errors, and exactly-once commit behavior.
- Do not change schema, persistence, scheduling, export, or recovery behavior.

## Required Tests

- Candidate preparation produces the expected summary without saving or mutating.
- Confirmation detail renders singular/plural staff wording, generation horizon, and saved-schedule presence from the summary.
- Existing import preparation, confirmation cancellation, and commit tests remain green.

## Validation

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

## Handoff Report

- Report the summary fields and confirmation copy.
- List files changed and focused/full validation.
- Preserve all pre-existing dirty files and do not stage or commit without explicit authorization.
