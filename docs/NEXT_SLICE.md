# Next Slice

## Active Slice: Redo Foundation 006 - Active Schedule Analytics Extraction

Status: ready after Redo Foundation 005 active-schedule export formatting extraction lands.

## Goal

Reduce `StaffSchedulerAppModel` analytics sprawl by extracting active-schedule analytics projection into a focused helper without changing the operator-facing metrics, alerts, or attention panel output.

## Allowed Files

- `Staff Scheduler/AppModel/StaffSchedulerAppModel.swift`
- `Staff Scheduler/AppModel/ActiveScheduleAnalyticsService.swift`
- `Staff Scheduler/Staff SchedulerTests/AppModel/StaffSchedulerAppModelTests.swift`
- `Staff Scheduler/Staff SchedulerTests/AppModel/ActiveScheduleAnalyticsServiceTests.swift`
- `docs/ISSUES.md`
- `docs/KNOWLEDGE.md`
- `docs/DECISIONS.md`
- `docs/NEXT_SLICE.md`

Do not edit scheduling engine rules, persistence schema, root SwiftUI layout, export helpers, Xcode project settings, or historical parity files in this slice.

## Required Behavior

- No user-visible behavior regression from Redo Foundation 005.
- Active schedule analytics, attention metrics, and alert ordering remain byte-for-byte equivalent for the same workspace inputs.
- `StaffSchedulerAppModel` delegates analytics shaping to a focused helper so future redo slices can continue separating projection, export, analytics, and mutation responsibilities.

## Required Tests

- Focused tests for the extracted analytics helper covering coverage counts, attention counts, fairness spread highlights, and ordered alert labels.
- Characterization coverage proving app-model analytics and attention-panel output remain unchanged after the extraction.

## Validation

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

## Handoff Report

- Summarize analytics boundary extracted and any behavior intentionally unchanged.
- Include tests added/updated.
- Include the exact validation command and result.
- Update this file to the next ready slice.
