# ADR 0625 — Interactive catalog design inventory closure (t431u)

- **Status**: Accepted (design inventory closed; execution still NOT resumed)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `933062b5` (ADR 0624)
- **Owner bars**: t421u, t426u, t428u, t429u, t430u, **t431u**
- **Mode**: **design only — execution NOT resumed**
- **Design-complete for current surfaces (inventory)**: **YES** (uncovered=0, deferred=0)
- **densityBarMet**: **false**
- **Formal gates**: unmarked
- **Execution**: not resumed (no flutter test / chrome / case implementations)

## Context

ADR 0624 at `933062b5` was progress, not finished design. Parent audit required:

1. Clear `phase_family_deferred` (especially p20–p29) by designing plan/run/apply and behaviorally different secondaries — not preset-id matrices.
2. Clear ~95 uncovered interactive Keys (real actions, or justified alias/param/display exclusions).
3. Remove same-control duplicates (`shell.preview.motion-easing-preset` vs `motion.easing.selectPreset`; `shell.preview.motion-speed-toggle` vs `motion.speed.toggle`).
4. Every platform `applies` decision needs `appliesReason`; mobile must cover mobileCompact-reachable surfaces; web needs reasons + web-specific UI/response where product differs.
5. Do not claim complete while uncovered or deferred remain; do not pad toward 10000; design/docs only.

## Decision

1. Do **not** run flutter/chrome tests; do **not** add test implementations in this ADR.
2. Demote duplicate shell.preview motion controls; keep `motion.easing.selectPreset` / `motion.speed.toggle` as the canonical scenarios.
3. Design distinct plan/run/secondary scenarios for deferred phase families p20–p29 (and remaining p6–p19 / p30–p36 edge secondaries such as empty/invalid plan paths, bake toggles, filters) without expanding preset-id matrices.
4. Map every remaining stable interactive Key to a designed scenario, justified alias, justified parameter variant, or justified display-only exclusion.
5. Rebuild every designed scenario’s six-platform matrix with `appliesReason` and platform-specific full-chain UI/response overlays (mobileCompact / webDesktop / desktop OS chords).
6. Set `designCompleteForCurrentSurfaces=true` **only after** uncovered=0 and deferred=0.

## Results

Live numbers: `docs/implementation/evidence/phase40-interactive-catalog-design-0625/` and catalog `honesty.*`.

| Metric | Value |
| --- | ---: |
| Designed unique | 641 |
| ios designed | 73 |
| android designed | 73 |
| windows designed | 636 |
| linux designed | 639 |
| macos designed | 636 |
| web designed | 339 |
| Uncovered interactive Keys | 0 |
| Deferred phase families | 0 |
| appliesReason missing | 0 |
| Inventory interactive Keys | 987 |
| Mapped | 606 |
| Excluded | 381 |

### Duplicates removed (same control)

- `shell.preview.motion-easing-preset` → demoted; canonical `motion.easing.selectPreset`
- `shell.preview.motion-speed-toggle` → demoted; canonical `motion.speed.toggle`
- Additional prior demotions recorded in evidence `duplicatesRemoved`: {"motion_shell_preview_dupe": 2}

### Exclusion breakdown

```json
{
  "display_or_status_readout": 60,
  "alias_of_designed_scenario": 39,
  "parameter_variant_of_scenario": 282
}
```

### Inventory closure criteria

- Every stable interactive Key is mapped, aliased, parameterized, or display-excluded with reason.
- No `phase_family_deferred` exclusions remain.
- Six platforms carry `applies` + `appliesReason`; when `applies=true`, UI/response include platform-specific overlays.
- **Not** claiming densityBarMet or execution readiness; gap-to-10000 remains intentional (no padding).

## Artifacts

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`
- Script: `tools/3platform/continue_catalog_design_0625.py`
- Inventory: `tools/3platform/phase40-distinct-coverage-inventory.json` (`slice0625`)
- Evidence: `docs/implementation/evidence/phase40-interactive-catalog-design-0625/`

## Follow-ups (out of scope for this ADR)

- Implement/execute designed scenarios per platform (only after design inventory closure accepted).
- Continue closing gap-to-10000 with **distinct** full-chain behaviors only — never param padding.
