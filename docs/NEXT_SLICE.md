# Next Slice

## Slice 019 Closeout And Slice 020 Planning Checkpoint

The 2026-08-13 documentation closeout records these durable repository facts:

- Slice 019 implementation checkpoint: `ba5b2c828f3590f1feba66bb640e558f2221429b`.
- Parent closeout checkpoint: `344f364a100eee5119f695d116aa199e26459dfa`.
- Slice 019 implementation branch: `slice/019-primary-action-keyboard-access`.
- Production scope: `Staff Scheduler/UI/RootWorkspaceView.swift`.
- Generate Schedule received native macOS Command-G keyboard access through `.keyboardShortcut("g", modifiers: [.command])`.
- The existing generation action path remained unchanged: `runAction { try model.generateSchedule() }`.
- The exact implementation delta was 1 insertion and 0 deletions.
- Tests changed: none.
- Focused validation: 18 passed, 0 failed, 0 skipped.
- Full macOS validation: 281 passed, 0 failed, 0 skipped.
- Implementation `git diff --check`: PASS.
- Remote verification found the exact Slice 019 SHA on GitHub, exactly one commit ahead of `344f364a100eee5119f695d116aa199e26459dfa`, with exactly one changed file and exactly one insertion.

Clear Schedules was inspected during Slice 019. It currently has no explicit destructive confirmation boundary and directly performs the clear operation. Because that safety boundary does not exist yet, no Clear Schedules keyboard shortcut was added.

Historical naming is preserved: Redo 016, Redo 017, and Redo 018 remain the names of those completed historical tracks. Continue plain `Slice` naming and `slice/...` branch naming for current and future work.

## Active Implementation Target: Slice 020 - Clear Schedules Destructive Confirmation

Slice 020 is planned and not implemented. Do not invent or record a Slice 020 checkpoint SHA until its real implementation checkpoint exists.

### Contract

- Add an explicit destructive confirmation boundary before Clear Schedules performs the existing clear operation.
- Cancellation must leave schedules unchanged.
- Confirmation must invoke the existing clear operation exactly once.
- Preserve current Clear Schedules enable/disable behavior.
- Preserve the existing clear operation after confirmation.
- Preserve current scheduling and persistence semantics.
- Do not add a Clear Schedules keyboard shortcut in Slice 020.
- Do not add import/export shortcuts.
- Do not perform broad accessibility cleanup.
- Do not refactor `RootWorkspaceView` merely because it is large.
- Implementation should contain code and directly necessary tests only.
- Handle Slice 020 documentation closeout separately after the real implementation checkpoint exists.

### Implementation handoff

Inspect the existing Clear Schedules control, its directly related tests, and the current clear operation before editing. Add the narrowest testable confirmation boundary, verify cancellation and exactly-once confirmation behavior, preserve enable/disable and scheduling/persistence semantics, run the focused and full macOS validation required for the implementation, then run `git diff --check` and confirm implementation path scope before checkpointing.
