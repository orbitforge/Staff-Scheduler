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
- Clear Schedules currently performs its destructive clear operation without an explicit confirmation boundary. Slice 019 correctly withheld a keyboard shortcut for that reason; Slice 020 is the bounded follow-up to add confirmation while preserving the existing operation and semantics.

## P2 - Future Hardening

- Add explicit schema migration policy before changing `WorkspaceState` persistence.
- Preserve the implemented recovery UI, hydration mutation gate, normalized decode errors, two-phase import, and deterministic file-action seams during future refactors.
- Add release hardening for accessibility, keyboard navigation, performance, and operator-facing diagnostics.
- Split redo architecture into focused services instead of repeating monolithic app model/view files.

## Current Baseline Evidence

- The latest validated runtime implementation checkpoint recorded here is Slice 019 at `ba5b2c828f3590f1feba66bb640e558f2221429b`, following Slice 018 checkpoint `71503d51f19e1353228299e282467e95663e0faa`.
- Slice 019 validation recorded 18 focused tests and 281 full macOS tests, all passing with 0 failures and 0 skips; implementation `git diff --check` also passed.
- Slice 019 changed only `Staff Scheduler/UI/RootWorkspaceView.swift`, with 1 insertion and 0 deletions; no tests changed.
- Slice 019's exact implementation SHA was verified remotely, exactly one commit ahead of parent closeout checkpoint `344f364a100eee5119f695d116aa199e26459dfa`, with exactly one changed file and exactly one insertion.
- Historical Redo 016 runtime checkpoint `a9f0330` and Redo 017 continuity checkpoint `ea20f81` remain preserved as historical topology, and Slice 018 remains the prior validated runtime checkpoint.
- Historical July 22 evidence recorded 279 tests with zero failures or skips using the command in `AGENTS.md`.
- Historical `xcodebuild test` validation also passed after narrowing app/test target settings to macOS.
- The first historical sandboxed build attempt failed from environment sandboxing, not Swift diagnostics.
- The successful build emitted pre-existing actor-isolation warnings but no compiler errors.
- Historical conflict-marker search passed with no `<<<<<<<`, `=======`, or `>>>>>>>` markers.
