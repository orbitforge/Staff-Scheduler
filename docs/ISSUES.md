# Issues And Risks

## P0 - Redo Guardrails

- Current app must remain buildable and testable while the redo is staged.
- Do not replace scheduling behavior without characterization tests that prove current behavior first.
- Manual schedules must be warned-and-preserved on staff/settings edits, not auto-cleared.

## P1 - Current Technical Risks

- `Staff Scheduler/UI/RootWorkspaceView.swift` is too large and mixes many SwiftUI feature surfaces.
- `Staff Scheduler/AppModel/StaffSchedulerAppModel.swift` is still large and mixes state, projection, export formatting, and mutation orchestration; analytics shaping now has a dedicated service boundary.
- Historical policy docs can mislead future work because old parity language does not match current native behavior.
- Xcode still emits a generic run-destination warning for the auto/user scheme even after target settings were narrowed to macOS.
- Duplicate asset catalogs exist and are identical; remove only after target membership is proven in a cleanup slice.
- The successful build still emits Swift 6 actor-isolation warnings in existing app-model projection helpers and several test conformances; these are warnings in the current Swift language mode but should be addressed before adopting Swift 6 mode.
- Historical commits are not uniformly bounded: the migration/checkpoint commits `c4d9f54` and `5f306db` span broad repository concerns. Future slice commits should be audited for path scope before staging.

## P2 - Future Hardening

- Add explicit schema migration policy before changing `WorkspaceState` persistence.
- Preserve the implemented recovery UI, hydration mutation gate, normalized decode errors, two-phase import, and deterministic file-action seams during future refactors.
- Add release hardening for accessibility, keyboard navigation, performance, and operator-facing diagnostics.
- Split redo architecture into focused services instead of repeating monolithic app model/view files.

## Current Baseline Evidence

- The last validated runtime implementation baseline is `a9f0330`, the completed Redo 016 commit based on recovery checkpoint `58644a2`.
- Its validation receipt records 281 passing macOS tests. Redo 017 is based on `a9f0330` and changes documentation only, so it does not add runtime evidence or replace that baseline.
- Once committed, Redo 017 provides the continuity/planning checkpoint for this reconciliation; `a9f0330` remains the last validated runtime implementation baseline covered by the 281-test receipt.
- Historical July 22 evidence recorded 279 tests with zero failures or skips using the command in `AGENTS.md`.
- Historical `xcodebuild test` validation also passed after narrowing app/test target settings to macOS.
- The first historical sandboxed build attempt failed from environment sandboxing, not Swift diagnostics.
- The successful build emitted pre-existing actor-isolation warnings but no compiler errors.
- Historical conflict-marker search passed with no `<<<<<<<`, `=======`, or `>>>>>>>` markers.
