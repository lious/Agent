# s10 I-035 DEV QA and minimal-repair loop v1 (Increment 3.81)

Status: official PLAN plus a DEV/interface implementation slice.
Base `d411227db35a77a0c4eef7a8b297f0647c74864d` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes the I-035 product loop that s10f / s10i and
the I-035 work item already name: `QAService.evaluate`,
`RepairPlanner.propose`, and a DEV review-surface protocol for 审片.
It composes the Increment 2.52 `QaBaselineCompiler` rules and does not
rewrite the frozen V-020 suite. This is not a real model evaluator, not
a measured precision/recall run, and not V-020 qualification.

## E1 — scope and non-claims

t170u authorizes completing planned leftovers, including protocol
bindings the official plans already describe. This increment does not
invent an unrelated product surface. It does not download production
weights, open a real QA model runtime, start paid generation, invent a
production DependencyIndex, or mark V-020 or I-035 complete. Gate
`V-020=qa` remains unmet. I-035 stays planned. Counts stay 0/62/12/13.
user_version stays 9. Increments 3.74–3.80 are not requalified.

A missing or unknown model score must not auto-pass a finding, must
not block manual review, and must not be auto-promoted to a paid
repair (ADR 0237, s8u). Unclear evidence location is escalated to a
human. A model may not score itself in an unbounded loop.

## E2 — DEV product loop

Official paths stay `packages/studio_quality/lib/{qa,repair}.dart` and
`test/quality/repair_scope/`. Synthetic / label fixtures only.

- `QaService.evaluate(subjects, profilePin, evidenceBudget)` returns
  `QAFinding[]` via the already-official baseline rules. Human labels
  and model scores stay in separate maps. `unknown` is not `pass`.
  An uncalibrated or low-confidence model score cannot auto-pass,
  especially a hard item. OCR-only picture claims, missing video
  understanding, and unconnected lip-sync stay `unknown`.
- `RepairPlanner.propose` targets the minimal failed closure, preserves
  already-passed shots (`passedShotsPaidRegenerated = 0`), does not
  rewrite a locked caption (`lockedCaptionRewritten = 0`), returns
  `NeedsReview` on a lock intersection, and caps default rounds at 2.
  An unapproved paid quote is `APPROVAL_REQUIRED`. An "automatic
  repair budget" is not a blank check.
- `ReviewSession` is the DEV 审片 surface, not a pixel UI. Hard
  `unknown` items require human confirm or block. No-cost, unlocked
  deterministic previews may be staged. A content-changing plan needs
  an explicit user accept. Recheck and rollback do not write a
  project document and do not start paid generation.

## E3 — deferred

V-020 precision/recall ≥0.8, a production held-out label run, paid
model evaluation, a visual 审片 UI, I-013 job archival, an I-014
RestoreService commit path, I-055 / I-059 / I-061, art-page widget
APIs, and FilmCraft operator mappings remain out of this slice.
