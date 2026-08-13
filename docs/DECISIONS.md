# Decisions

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

Decision: Treat the normalized persistence/import/export/recovery behavior as the current source truth, leave the next contract on the unimplemented validated-import summary, and do not rewrite runtime code during documentation reconciliation.

Rationale: The full suite is green, the repaired file workflows are test-backed, and a safe candidate summary is the smallest remaining usability improvement in this area.

## 2026-07-22: Historical Commit Stack Is Not Uniformly Bounded

Decision: Record the historical commit-stack audit honestly. Broad migration/checkpoint commits remain historical context; future slices must use bounded paths and must not stage unrelated files.

Rationale: The existing migration commits predate the current slice discipline and contain intentionally broad repository moves. Rewriting history is outside this documentation-only slice.
