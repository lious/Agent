# ADR 0610 — Counting v5 + purge 0609 tautologies + honest recount

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `e3ee810c` (ADR 0609)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v5**

## Decision

### Revocation

ADR 0609’s Linux `densityBarMet=true` claim is **INVALID** under t421u and is **revoked**.

| Revoked 0609 claim | Value |
| --- | --- |
| designedDistinctApprox | ~13763 |
| linuxCoveredDistinctApprox | ~13753 |
| densityBarMet | true |
| newDistinctTestsApprox | ~2729 |

**Why:** `commercial_distinct_v4_0609_*` suites largely asserted `Type`/`isNotNull`, `toString().contains(name)`, or catalog-id string shape (`startsWith('BEHAVIOR.')`, `split('.').length`) with **zero product behavior**. Covered≈13753 on those tautologies does not satisfy t421u.

### Counting rule v5

A catalog row is `covered_distinct` on a platform **only if** a named test **exercises the product contract** (mutation, refuse code, return-value semantics, UI interaction with state change, catalog integrity with uniqueness/membership checks tied to product presets, planner `plan()` graph/ok semantics, etc.).

| Kind | Covered when |
| --- | --- |
| EXISTING | Named non-mega test file+title exist **and** the body exercises a product contract |
| EXC | Named EXC refuse/assert for that code |
| BEHAVIOR | Named test title targets the row id **and** the body exercises product contract |

**Does not count:**

- `type` / `isNotNull`-only
- `toString`-only
- catalog-id string tautologies
- package allowlists
- param megas
- raw enum / Key scrapes

### Purge

- Deleted **145** weak `commercial_distinct_v4_0609_*` files (**2729** tests)
- Removed **2729** EXISTING rows sourced from those files
- Demoted **2729** BEHAVIOR rows that relied on 0609 tautology evidence

### New real batch (quality over bar-rush)

- `commercial_distinct_v5_0610_behavior_linux_test.dart` in color_hdr / interchange / audio_dsp / billing
- Asserts: preset catalog integrity, `planner.plan` ok/filterGraph contracts, invalid-width refuse, billing clock rollback refuse, mixer construction
- **+real tests ≈71** (all pass)

### Inventory after 0610 (v5)

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **11105** |
| Linux coveredDistinctApprox | **8437** |
| Linux gapToFloor | **1563** |
| EXISTING covered / designed | **7276 / 7286** |
| EXC covered / designed | **1033 / 1033** |
| BEHAVIOR covered / designed | **128 / 2786** |
| Linux densityBarMet | **false** |
| Formal gates | **unmarked** |

## Consequences

- Linux distinct-coverage bar remains **unmet** under honest v5 counting.
- Further growth must add **real product-contract** 1:1 tests — not tautologies or allowlist flips.
