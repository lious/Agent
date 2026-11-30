# Increment 3.81 reviews

## Review 1 — plan binding
s10f / s10i and the I-035 work item already name QAService,
RepairPlanner, and 审片. Official paths stay
packages/studio_quality/lib/{qa,repair}.dart and
test/quality/repair_scope/. The Increment 2.52 QaBaselineCompiler
rules are composed, not forked. The frozen V-020 suite is not
rewritten.

## Review 2 — acceptance gates
Already-passed shots are not paid-regenerated. Locked captions are
not rewritten. Low confidence cannot auto-pass. Unapproved paid
quotes are APPROVAL_REQUIRED; a no-cost unlocked deterministic
preview may be staged. Default rounds are capped at 2. Unclear
model-only findings escalate to a human and cannot loop on
self-score. Recheck and rollback do not write a project document.

## Review 3 — non-claims
Gate V-020=qa remains unmet, so I-035 stays planned. Counts stay
0/62/12/13. Precision/recall is not claimed. Paid generation is not
started. No pixel 审片 UI, production DependencyIndex, production
weights, or real inference runtime is opened. user_version stays 9.
Increments 3.74–3.80 are not requalified. I-037 remainingAcceptance
stays empty and the FTS remainingScope sentence is unchanged.
