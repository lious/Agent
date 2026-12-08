# ADR 0624 — Interactive catalog design continuation (t431u)

- **Status**: Accepted (design continuation)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `6b2eb44e` (ADR 0623)
- **Owner bars**: t421u, t426u, t428u, t429u, t430u, **t431u**
- **Mode**: **design only — execution NOT resumed**
- **Design-complete**: **NO**
- **densityBarMet**: **false**
- **Formal gates**: unmarked

## Context

ADR 0623’s “design-complete” claim was rejected. Parent audit found remaining parameter clones, weak full-chain rows, and missing Keyed surfaces. t431u requires finishing cross-platform case **design** before any implementation/execution.

## Decision

1. Do **not** run flutter/chrome tests; do **not** add test implementations.
2. Demote remaining clones / weak / view-only designed rows (locales LTR clones, region id clones, subscription annual SKU, all `pro.preset.select.p*`, compact `.focus` dupes, `ai.action.runUnavailable.*` escape-hatch set, `modelPack.capability.preflight.*`, weak p6–p16 “unavailable allowed” runners).
3. Keep only behaviorally distinct pairs where outcomes differ (locale **en LTR** vs **ar RTL**; region **us** vs **cn**; subscription free / pro-monthly / cloud-credits outcome classes).
4. Add distinct full-chain designs for audited missing surfaces (motion/bezier, keyframe curve, opacity gesture, multi-move, snap, cast, keymaps, live-filter compare, playback HUD, phase success runners, and further Keyed actions).
5. Inventory stable interactive Keys in `studio_editor_ui/lib` → map each to a designed scenario, an explicit exclusion (param/alias/display/family-secondary), or **uncovered**.
6. **Do not** claim design-complete while uncovered interactive Keys remain.

## Results

Live numbers are in `docs/implementation/evidence/phase40-interactive-catalog-design-0624/design-review.json` and catalog `honesty.*`.

- Designed unique and per-platform counts: see evidence / honesty
- Clones/weak removed: see `clonesRemoved`
- Surfaces added: see `surfacesAdded`
- Remaining uncovered interactive Keys: listed in evidence (not zero → **not complete**)
- Execution: not resumed

## Artifacts

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`
- Script: `tools/3platform/continue_catalog_design_0624.py`
- Inventory: `tools/3platform/phase40-distinct-coverage-inventory.json` (`slice0624`)
- Evidence: `docs/implementation/evidence/phase40-interactive-catalog-design-0624/`

## Explicit statement

**Design is NOT complete.** Uncovered interactive product Keys remain. Execution has **not** resumed. Next design passes must clear uncovered Keys with distinct full-chain contracts (or explicit exclusions), without parameter padding toward 10000.

## Consequences

- ADR 0623 design-complete claim revoked.
- Implementation/execution remains blocked under t429/t431 until design inventory is accepted as complete or remaining uncovered Keys are explicitly scoped out by owner.
