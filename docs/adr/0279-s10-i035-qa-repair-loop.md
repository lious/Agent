# ADR 0279 — I-035 DEV QAService, RepairPlanner, and review surface

Status: accepted Increment 3.81 plan plus DEV/interface implementation.
Base `d411227db35a77a0c4eef7a8b297f0647c74864d` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 I-035 DEV QA and minimal-repair loop v1](../studio/spec/s10-i035-qa-repair-loop-v1.md).

This increment officializes the already-named I-035 product loop on
`packages/studio_quality/lib/{qa,repair}.dart`: evaluate, propose a
minimal repair, and review findings on a DEV 审片 surface. It reuses
the Increment 2.52 baseline rules, uses label fixtures only, and does
not claim V-020 precision/recall, start paid generation, or mark
I-035 complete. Gate `V-020=qa` remains unmet, so I-035 stays planned.
Passed shots are not paid-regenerated, locked captions are not
rewritten, low confidence does not auto-pass, and repair rounds /
paid quotes cannot exceed the approved cap.
