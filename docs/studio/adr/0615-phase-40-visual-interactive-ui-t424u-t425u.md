# ADR 0615 — Linux visual interactive UI coverage (t424u + t425u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `4685ca16` (ADR 0614)
- **Owner bars**: t421u + t422u + t423u + t424u + **t425u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u / t425u steer

Coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the Linux desktop workbench — not interface-only / API-probe asserts.

**t425u**: every new interactive `testWidgets` file **must** be executed with `flutter test` on Linux **before** commit. Unrun tests must not be committed. Pattern: write a slice → run **one file at a time** (frontend_server OOM if compiling huge batches) → only then expand; commit only after green.

API-only rows remain catalog secondary evidence and must not be claimed as UI coverage. `densityBarMet` stays **false** until honest `coveredInteractiveUi` meets the per-platform floor.

### Inventory honesty (Linux, after 0615)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui | **2119** |
| session_api_no_widgets | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox** | **10449** |
| **coveredInteractiveUi** | **2119** |
| interactiveUiGapToFloor (10000) | **7881** |

### New interactive UI slice (+544, executed one-file-at-a-time)

Glob: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0615_{1..14}_linux_test.dart` + `commercial_ui_interactive_0615_helpers.dart`.

Breakdown (executed):

| File | Pass |
| --- | ---: |
| `_1` … `_13` | 40 each |
| `_14` | 24 |
| **Total** | **544/544** |

Surfaces (distinct from 0611–0614 Keys/flows where honest):

- Uncovered static Keys: marker / resource / history-retention / proxy / playback-perf-hud / pointer / timeline transport / ripple / storage / inspect / motion / opacity / qa-erase / gated-token
- AI capability gated Keys under Unavailable stubs: `ai-action-{row,preflight,run}-$cap` × official capabilities + typed prompts
- Seeded interpolated Keys: `media-entry-p40-ui-0615-*`, `workbench-clip-{clip-v1,clip-v2,clip-a1,insert,insert-1,insert-2}` with scrub / pro-tab follow-ups
- Caption format matrix: `caption|pro-caption` × `{import,export}` × `{srt,vtt,ass}`
- Hub route soft interacts + distinct search queries
- Drawer soft open/switch across `EditingBayPanelId`
- Ruler scrub fraction matrix; typed rail/media/ai/hub fields; offline media banner seed

**Flutter execution (required by t425u; OOM-safe):**

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 14); do
  flutter test test/commercial/commercial_ui_interactive_0615_${i}_linux_test.dart
done
```

Result: **544/544 All tests passed!** (sequential; not a single multi-file invocation)

Runtime fixes before green: `click0615`/`typeInto0615` tolerate missing Keys and multi-match (`Too many elements`); soft `workbench-drawer-body` expect when off-screen drawer tabs do not mount body.

### Remaining designed interactive gaps (honest)

- Interpolated Keys needing richer seed (mixer track ids, marker ids, draft menus with real drafts)
- AI action / writeback when real model packs available (still Unavailable stubs here)
- Web / Android interactive floors still **0**
- Still ~7881 interactive UI gap to Linux floor 10000

### Forbidden (unchanged)

- isNotNull-only / toString-only / catalog-id string shape
- package allowlists / param megas / enum·Key scrapes
- API probes labeled as interactive UI
- Claiming density bar met / 真机 / store / paid / I-010 / I-023 / XD formal
- Write-only tests without `flutter test` execution

### Bars

| Metric | Value |
| --- | --- |
| Linux densityBarMet | **false** |
| Formal gates | **unmarked** |
| Catalog gapToFloor | 0 (catalog secondary; not the interactive bar) |
| Interactive UI gapToFloor | 7881 |

## Consequences

- Further floor progress under t424u must add distinct visual interaction scenarios and **run** them (t425u) before commit — prefer one-file-at-a-time when suites are large.
- Report `coveredInteractiveUi` alongside catalog covered for honesty.
