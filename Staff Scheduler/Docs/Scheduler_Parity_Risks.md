# Scheduler Parity Risks

Last updated: June 30, 2026

Status: historical/native-state risk ledger. Active planning now lives in root `docs/`.

## Current Risks

- Documentation drift risk: planning artifacts can lag behind current implemented/tested behavior.
- Project-structure ambiguity risk: stale Xcode groups or legacy labels can mislead future cleanup slices.
- Test-location drift risk: duplicate or out-of-tree copies can cause false confidence during maintenance.
- Redo drift risk: replacing the current app without characterization tests can lose working native behavior.
- Manual-schedule trust risk: preserving manual schedules silently after material input edits can leave operators trusting stale assumptions.

## Guardrails For Cleanup Slices

- Prefer documentation corrections and naming clarity over broad deletion.
- Keep all cleanup behavior-neutral: no changes to scheduling logic, generation policy, or persistence semantics.
- Require at least `xcodebuild build-for-testing` verification after project-file/doc hygiene edits.
- Follow root `AGENTS.md` and `docs/NEXT_SLICE.md` for active scope and validation.
