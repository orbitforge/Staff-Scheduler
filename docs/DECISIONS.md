# Decisions

The dated entries below preserve decisions made at their historical checkpoints. The 2026-08-13 entries define durable runtime-baseline terminology and the forward recommendation.

## 2026-06-30: Full Redo, Staged In This Repo

Decision: Rebuild the native app in stages inside this repository while retaining the current app as the reference implementation.

Rationale: The current app builds and tests pass, but large monolithic files and stale planning artifacts make future evolution risky. Keeping the current app available gives the redo a concrete regression oracle.

## 2026-06-30: Slice-Driven Markdown Workflow

Decision: Use `AGENTS.md`, `docs/NEXT_SLICE.md`, `docs/ISSUES.md`, `docs/KNOWLEDGE.md`, and `docs/DECISIONS.md` as the operating system for future Codex work.

Rationale: The project has been changed by many agents and models. A small explicit workflow reduces drift and prevents future broad rewrites without validation.

## 2026-06-30: Native Behavior Is Canonical

Decision: Swift sources and in-tree tests define current behavior. Historical PWA parity docs are reference-only.

Rationale: The native app has already moved beyond strict PWA parity. Reintroducing parity as an implicit acceptance gate would conflict with current tests and product direction.

## 2026-06-30: Warn And Preserve Manual Schedules

Decision: Staff/settings edits should preserve existing manual schedules, but the app should mark them potentially stale and offer regenerate/clear actions.

Rationale: Auto-clearing manual schedules risks data loss. Silent preservation risks operator trust. A warning preserves user work while making stale assumptions visible.

## 2026-06-30: No New Dependencies In Foundation Slices

Decision: Foundation slices must use existing Swift/Xcode capabilities and add no third-party dependencies.

Rationale: The redo needs clearer boundaries before adding package-management and dependency risk.

## 2026-07-22: Final Reconciliation Keeps the Next Slice Narrow

Decision: At the July 22 checkpoint, treat the normalized persistence/import/export/recovery behavior as the current source truth, leave the next contract on the then-pending validated-import summary, and do not rewrite runtime code during documentation reconciliation.

Rationale: The full suite is green, the repaired file workflows are test-backed, and a safe candidate summary is the smallest remaining usability improvement in this area.

## 2026-07-22: Historical Commit Stack Is Not Uniformly Bounded

Decision: Record the historical commit-stack audit honestly. Broad migration/checkpoint commits remain historical context; future slices must use bounded paths and must not stage unrelated files.

Rationale: The existing migration commits predate the current slice discipline and contain intentionally broad repository moves. Rewriting history is outside this documentation-only slice.

## 2026-08-13: Historical Separation Of Runtime Baseline And Continuity Checkpoint

Decision: At the historical Redo 017 planning checkpoint, record recovery checkpoint `58644a2` separately from the then-last validated runtime implementation baseline, completed Redo 016 commit `a9f0330`, which carries the 281-test macOS validation receipt. Historical branch `redo/017-continuity-reconciliation` was based on `a9f0330`, changed documentation only, and produced continuity checkpoint `ea20f81`.

Rationale: `58644a2` records the recovered repository state, while `a9f0330` records the completed runtime implementation and its validation evidence at that earlier point in the redo. Redo 017 kept that runtime baseline unchanged while making planning continuity durable before Slice 018.

## 2026-08-13: Historical Redo 018 Import Flow Decomposition Decision

Decision: At the historical planning checkpoint, recommend Redo 018 as a focused extraction of the workspace import file-action and confirmation helpers from `RootWorkspaceView.swift` into a dedicated UI boundary, with focused tests and no user-facing behavior change.

Rationale: `RootWorkspaceView` remains a large mixed-surface file, while the import summary now provides a stable value-only seam. A narrow extraction reduces co-location risk and preserves candidate opacity, hydration/recovery behavior, schema stability, and the current regression oracle.

## 2026-08-13: Slice 018 Closeout And Slice Naming Transition

Decision: Record Slice 018 as completed and validated at runtime checkpoint `71503d51f19e1353228299e282467e95663e0faa`, on historical implementation branch `redo/018-workspace-import-flow-boundary`. Its focused validation passed 18 tests, its full macOS validation passed 281 tests, and implementation `git diff --check` passed. Preserve Redo 016, Redo 017, and Redo 018 as historical names; beginning with the next implementation work, use `Slice 019` and normally use `slice/...` implementation branches. Set Slice 019 to Primary Schedule Action Keyboard Access, without recording an implementation SHA until that checkpoint exists.

Rationale: The documentation closeout makes the real Slice 018 implementation and validation checkpoint durable, prevents historical Redo naming from leaking into future work, and keeps the next keyboard-access slice bounded to the existing Generate Schedule and Clear Schedules safety surfaces.

## 2026-08-13: Slice 019 Keyboard Access And Slice 020 Safety Boundary

Decision: Record Slice 019 as completed and validated at implementation checkpoint `ba5b2c828f3590f1feba66bb640e558f2221429b`, on branch `slice/019-primary-action-keyboard-access`, with parent closeout checkpoint `344f364a100eee5119f695d116aa199e26459dfa`. The slice added Command-G keyboard access to Generate Schedule in `RootWorkspaceView.swift` through one insertion, changed no tests, and preserved the existing generation action path. Focused validation passed 18 tests, full macOS validation passed 281 tests, and implementation `git diff --check` passed.

The existing Clear Schedules flow was inspected and found to have no explicit destructive confirmation boundary; it directly performs the clear operation. Therefore Slice 019 intentionally added no Clear Schedules keyboard shortcut. Establish Slice 020 as the next planned target: add the confirmation boundary, leave schedules unchanged on cancellation, invoke the existing clear operation exactly once on confirmation, and preserve enable/disable, scheduling, and persistence semantics. Slice 020 is planned, not implemented, and must not receive a fabricated checkpoint SHA.

Rationale: Keyboard access is safe for the existing Generate Schedule action, while a destructive Clear Schedules shortcut needs an explicit confirmation boundary first. Keeping that safety improvement in its own bounded slice avoids broadening Slice 019 into unrelated accessibility or scheduling work.
