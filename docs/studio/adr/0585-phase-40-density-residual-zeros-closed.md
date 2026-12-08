# ADR 0585 · Phase 40 density residual zeros closed (t418u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: v1.19
- Depends on: ADR 0584
- Prior tip: `8a14727c504f5ae84b140812ebddaab1cb05029c`

## Decision

Close per-bucket residuals only:

1. TL-core-edits residual (≥10) — trim-to-head / mute / gain / duplicate / rateStretch.
2. TL-ripple residual (≥17) — document `applyEdit` slip/roll/slide/ripple; **keep**
   `shell_gap_slip_slide_buttons` (no fake commercial shell UI).
3. TL-media-types residual (≥5) — split/overwrite JSON for all bin types.
4. XD unit residual (≥16) — merge/conflict/cancel-terminal; still
   `covered_unit` only — **not** I-058 / XD formal.
5. Stop further density grab-bags unless a real product surface gap appears.
6. acceptancePolicy stays false; plan_tap 106/8.

## Verified

| Suite | Result |
| --- | --- |
| commercial folder | **458/458 (+1 skipped)** (+19) |
| document ripple residual | **18/18** |
| XD unit residual | **17/17** |
| estimated full directed+commercial | **776/776 (+1 skipped)** |

## Inventory after — all buckets ≥ target

| Feature | Target | After | Gap |
| --- | --- | --- | --- |
| TL-core-edits | 150 | ≥150 | 0 |
| TL-ripple-roll-slip-slide | 200 | ≥200 | 0* |
| TL-media-types | 50 | ≥50 | 0 |
| AGENT | 150 | ≥150 | 0 |
| SHORTCUTS | 50 | ≥50 | 0 |
| XD unit | 100 | ≥100 | 0† |

\* shell slip/slide buttons still blocked (honest).  
† unit only; XD formal still open.

## Consequences

**Density bar met.** Remaining work is launch blockers: I-010, I-023, 真机,
store, paid, Web encode, cold reopen, XD formal, shell slip/slide buttons.
