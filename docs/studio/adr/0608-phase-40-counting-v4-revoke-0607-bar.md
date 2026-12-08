# ADR 0608 — Counting v4 + revoke 0607 densityBarMet + honest recount

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `87ab6af2` (ADR 0607)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)

## Decision

### Revocation

ADR 0607’s Linux `densityBarMet=true` claim is **INVALID** under t421u and is **revoked**.

| Revoked 0607 claim | Value |
| --- | --- |
| designedDistinctApprox | ~10601 |
| linuxCoveredDistinctApprox | ~10600 |
| densityBarMet | true |

**Why:** `coveredAllowlistPackages` + smoke/“engagement” fixtures flipped hundreds of `BEHAVIOR`/`EXISTING` rows to `covered_distinct` without a dedicated named assert per behavior (~+2745 covered on ~492 new tests; flippedBehavior ≈891, flippedExisting ≈1037). That is package-level allowlist unlocking — the same class of dishonesty as param megas / enum scrapes.

### Counting rule v4

A catalog row is `covered_distinct` on a platform **only if** there exists a **named test whose primary assert targets that row’s behavior** (1:1, or an explicit documented mapping via test title / `v4Evidence` inventory link).

| Kind | Covered when |
| --- | --- |
| EXISTING | Credited **named non-mega** test file + test title still exist as the row’s `source` |
| EXC | A **named** EXC refuse/assert test exists for that code (`EXC.CODE` in test title) |
| BEHAVIOR | A named test title targets that row id (`BEHAVIOR.…` in title) with a real product assert |

**Forbidden:**

- whole-package allowlist unlock after smoke
- flipping all `type_*` / `BEHAVIOR.*` for a package because one API constructed
- mega/param grids, raw enum/Key scrapes

`coveredAllowlistPackages` is **archived** and no longer unlocks coverage.

### Inventory after 0608 (v4)

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~11034** |
| Linux coveredDistinctApprox | **~8295** |
| Linux gapToFloor | **~1705** |
| EXISTING covered / designed | **~7205 / ~7215** |
| EXC covered / designed | **1033 / 1033** |
| BEHAVIOR covered / designed | **~57 / ~2786** |
| densityBarMet | **false** |

### New honest 1:1 batch

- `commercial_distinct_v4_behavior_1to1_linux_test.dart` across motion_fx / color_hdr / interchange / model_runtime / prefab / voice / sdk / text_shaper / image_editor / model_install — test titles embed `BEHAVIOR.*` ids
- `commercial_distinct_v4_exc_refuse_linux_test.dart` — named asserts for residual EXC codes
- **+tests ≈433**

## Consequences

- Linux distinct-coverage bar remains **unmet** under honest v4 counting.
- Formal acceptances unmarked.
- Further growth must add **1:1 named tests**, not allowlist flips.
