# Staff Scheduler Agent Guide

This repository is moving into a staged native macOS redo. The current app is the reference implementation and regression oracle until the replacement reaches parity.

## Scope Rules

- Treat `docs/NEXT_SLICE.md` as the active implementation contract.
- Do not widen a slice beyond its listed files, behaviors, and validation commands.
- Preserve existing app behavior unless the active slice explicitly changes it.
- Do not delete current Swift app code while it is still the reference implementation.
- Do not add external dependencies in redo foundation slices.
- Keep generated build products, DerivedData, and local app data out of the repo.

## Source Of Truth

- Native behavior is canonical: Swift sources and in-tree tests define current behavior.
- Historical PWA parity material is reference-only and must not override current tests without a documented decision.
- Durable project decisions belong in `docs/DECISIONS.md`.
- Scheduling/domain facts belong in `docs/KNOWLEDGE.md`.
- Bugs, risks, and cleanup targets belong in `docs/ISSUES.md`.

## Validation

Default validation for code/project slices:

```sh
xcodebuild test -quiet -project "Staff Scheduler.xcodeproj" -scheme "Staff Scheduler" -configuration Debug -destination "platform=macOS" -derivedDataPath /tmp/StaffSchedulerDerivedData10 CODE_SIGNING_ALLOWED=NO
```

If sandboxed Xcode fails with sandbox or CoreSimulator noise, retry the same command outside the sandbox before classifying it as a project failure.

## Handoff Expectations

- Report exactly which slice was implemented.
- List files changed and validation run.
- Call out any pre-existing dirty files that were preserved.
- Leave `docs/NEXT_SLICE.md` ready for the next agent before finishing a slice.
