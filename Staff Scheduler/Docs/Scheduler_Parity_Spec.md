# Scheduler Parity Spec

Last updated: June 30, 2026

Status: archival parity reference only (native app behavior is now canonical).

## Current Intent

- This repo no longer treats the archived web scheduler as a strict parity target.
- Native scheduling behavior, tests, and app-model contracts in this tree are the source of truth.
- Parity-oriented rule archaeology remains useful only for regression diagnosis, not as a required acceptance gate.

## Operational Source Of Truth

- Active behavior: `Staff Scheduler/` Swift sources + in-tree tests under `Staff Scheduler/Staff SchedulerTests/`.
- Progress/status: root `docs/` workflow plus `Docs/Rebuild_Log.md`.
- Legacy parity catalog/reference artifacts: `Parity List.txt` and `Rule Policy Matrix.txt` (historical planning context).
- Current redo scope gate: root `docs/NEXT_SLICE.md`.
