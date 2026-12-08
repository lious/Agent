# ADR 0584 · Phase 40 density — remaining gaps slice (t418u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: v1.18
- Depends on: ADR 0583
- Prior tip: `d075efa83c8ea8eff72f04fa953f085bdf794895`

## Decision

1. Core edits dense on `DesktopWorkbenchSession` (insert/overwrite/splitAll/trim-to-head/duplicate/select/marks/lift-extract).
2. Ripple family dense2 via **applyEdit** (more slip/roll/slide, range delete, linked AV, caption+ripple) — **no fake shell slip/slide UI**.
3. Media-type dense2 + caption/subtitle writeback slots.
4. Platform shortcut override dense2 (primary/bare/textField negatives × mac/linux/windows).
5. XD handoff unit dense (verify/tamper/offline takeover/cancel/journal/fence) — **`covered_unit` only; NOT XD/I-058 formal**.
6. acceptancePolicy stays false; plan_tap remains 8.

## Verified

| Suite | Result |
| --- | --- |
| commercial folder | **439/439 (+1 skipped)** (+152) |
| document ripple dense2 | **66/66** |
| XD unit dense | **63/63** |
| estimated full directed+commercial | **757/757 (+1 skipped)** |

## Inventory after

Feature-bucket sum ≈ **706 / target 700** (met in aggregate). Remaining honest gaps: TL-core ~10, ripple ~17, media ~5, XD unit ~16; **shell_gap_slip_slide_buttons**; XD formal still open.

## Consequences

Density campaign largely meets the 700 aggregate bar; launch checklist still red.
