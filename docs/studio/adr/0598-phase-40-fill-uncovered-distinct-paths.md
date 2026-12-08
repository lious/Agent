# ADR 0598 — Fill real uncovered distinct paths (Linux)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `b196f70d86c2b59f98d622c1b71666307e02a0ea` (ADR 0596)
- **Owner bars**: t421u + t422u (mutually distinct; per-platform ≥5000; no mega param counting)

## Decision

1. Prefer **designed-but-uncovered** production branches (remaining `EXC.*` codes, untapped shell `Key`s) over re-crediting already-named tests.
2. Land new focused Linux distinct suites that each assert a different refuse/UI path.
3. Recount inventory v2; grow designed only from real code discoveries.
4. Do **not** claim `densityBarMet`. Document remaining EXC gaps as real (archive/CAS/etc.) needing heavier fixtures — not invent param grids.

## New suites (this ADR)

| Suite | Result |
| --- | --- |
| `commercial_distinct_exception_codes_linux_test` | **41/41** |
| `commercial_distinct_media_cache_codes_linux_test` | **8/8** |
| `commercial_distinct_shell_keys_linux_test` | **6/6** |
| **New distinct tests** | **55** |

## Inventory after 0598

| Metric | Value |
| --- | --- |
| Linux coveredDistinctApprox | ~2772 |
| Linux gapToFloor | ~2228 |
| designedDistinctApprox | ~3092 |
| exceptionCodesCoveredLinux | ~268 / 540 (still ~272 gap) |
| shellKeysCoveredLinux | ~31 / 34 |
| densityBarMet | **false** |

Audit note: ADR 0596's ~2518 was largely existing non-mega re-credit; 0598 adds new covered IDs and honest EXC mention credit.

## Consequences

Formal acceptances unmarked. Web encode files untouched. More real EXC branches remain.
