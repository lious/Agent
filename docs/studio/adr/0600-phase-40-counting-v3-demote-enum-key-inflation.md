# ADR 0600 — Counting rule v3: demote enum/Key inflation; continue real distinct coverage

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `1ea1921d` (ADR 0599)
- **Owner bars**: t421u + t422u + t423u (per-platform floor **10000**)

## Decision

### Counting rule v3

A row counts toward designed/covered floors **only** if it is a **mutually distinct product behavior**:

- different op
- refuse reason with **different semantics**
- UI path that does **different work**
- media role interaction
- state machine transition

**Not** automatic catalog rows (demoted to `candidatesMine` only):

- raw `product_enum` members (~2477 in 0599) — unless each maps to a different user-visible behavior with a dedicated test
- raw literal `Key('...')` scrapes (~1678 in 0599, including noise like `UIKEY.SVG `) — unless mapped to a distinct UI path with a dedicated test

**Do not** plan to hit 10000 by writing one test per enum value / per Key string.

### Inventory fix

| Metric | ADR 0599 (revoked inflation) | ADR 0600 (v3 cleaned) |
| --- | --- | --- |
| designedDistinctApprox | ~10870 | **~6764** (named + EXC only) |
| Linux coveredDistinctApprox | ~4184 | **~3624** (allowlist named + asserted EXC; Key scrape “covered” removed) |
| Linux gapToFloor (10000) | ~5816 | **~6376** |
| densityBarMet | false | **false** |

Demoted: **~2477** enum rows + **~1678** Key scrape rows from the designed catalog.

Designed after cleaning (**~6764**) remains **below** floor 10000. Further growth must come from real product behaviors (including mining candidates into dedicated tests), not grids.

### New distinct Linux batch (this ADR)

| Suite | Result |
| --- | --- |
| `commercial_distinct_exc_audio_caption2_linux_test` | **20/20** |
| `commercial_distinct_session_ops3_linux_test` | **20/20** |
| `commercial_distinct_archive_exc3_linux_test` | **9/9** |
| **New distinct tests** | **~49** |

## Consequences

Formal acceptances unmarked. No param megas. PROXY/PEER/IDENTITY/PLAN/FFMPEG EXC families still open for heavier adapters.
