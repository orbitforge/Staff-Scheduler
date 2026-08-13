# Next Slice

## Slice 018 Closeout And Slice 019 Planning Checkpoint

The 2026-08-13 documentation closeout records these durable repository facts:

- Recovery checkpoint: `58644a2`.
- Historical Redo 016 validated runtime checkpoint: `a9f0330`, the completed Redo 016 commit with the 281-test macOS validation receipt.
- Historical Redo 017 continuity checkpoint: `ea20f81`, the documentation-only continuity reconciliation.
- Slice 018 validated runtime checkpoint: `71503d51f19e1353228299e282467e95663e0faa`.
- Historical Slice 018 implementation branch: `redo/018-workspace-import-flow-boundary`.
- Slice 018 focused validation: 18 passed, 0 failed, 0 skipped.
- Slice 018 full macOS validation: 281 passed, 0 failed, 0 skipped.
- Slice 018 implementation `git diff --check`: PASS.

Historical naming is preserved: Redo 016, Redo 017, and Redo 018 remain the names of those completed historical tracks. Beginning with the next implementation work, use `Slice 019` naming rather than extending the historical `Redo` prefix; future implementation branches should normally use `slice/...` naming.

Historical context: the July 22 reconciliation recorded 279 tests and an intentionally dirty worktree. Those facts describe that earlier checkpoint and are not the Slice 018 baseline.

## Active Implementation Target: Slice 019 - Primary Schedule Action Keyboard Access

No Slice 019 implementation checkpoint exists yet. Keep Slice 019 deliberately small.

### Intended behavior

- Add appropriate keyboard access for Generate Schedule.
- Inspect the existing Clear Schedules destructive flow before assigning any keyboard shortcut.
- Add keyboard access for Clear Schedules only if the current confirmation and safety behavior makes that safe without broadening the slice.
- Preserve all existing generation, clear, enable/disable, confirmation, persistence, and scheduling behavior.

### Scope boundaries

- Do not include Import Workspace or Export Workspace keyboard work.
- Do not include broad accessibility cleanup.
- Do not refactor `RootWorkspaceView` merely because it is large.
- Slice 019 implementation should contain code and directly necessary tests only.
- Handle documentation closeout separately after the Slice 019 implementation checkpoint exists.

### Implementation handoff

Inspect the existing Generate Schedule and Clear Schedules controls, their directly related tests, and the destructive confirmation path before editing. Validate the focused behavior and the full macOS suite, then run `git diff --check` and confirm the implementation path scope before checkpointing. Record the real Slice 019 checkpoint SHA only during its later documentation closeout.
