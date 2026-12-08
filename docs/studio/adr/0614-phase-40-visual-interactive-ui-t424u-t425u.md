# ADR 0614 — Linux visual interactive UI coverage (t424u + t425u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `72f24751` (ADR 0613)
- **Owner bars**: t421u + t422u + t423u + t424u + **t425u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u / t425u steer

Coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the Linux desktop workbench — not interface-only / API-probe asserts.

**t425u**: every new interactive `testWidgets` file **must** be executed with `flutter test` on Linux **before** commit. Unrun tests must not be committed. Pattern: write a slice → run → only then expand; commit only after green.

API-only rows remain catalog secondary evidence and must not be claimed as UI coverage. `densityBarMet` stays **false** until honest `coveredInteractiveUi` meets the per-platform floor.

### Inventory honesty (Linux, after 0614)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui | **1575** |
| session_api_no_widgets | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox** | **9905** |
| **coveredInteractiveUi** | **1575** |
| interactiveUiGapToFloor (10000) | **8425** |

### New interactive UI slice (+590, executed one-file-at-a-time)

Glob: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0614_{1..15}_linux_test.dart` + `commercial_ui_interactive_0614_helpers.dart`.

Breakdown (executed):

| File | Pass |
| --- | ---: |
| `_1` … `_14` | 40 each |
| `_15` | 30 |
| **Total** | **590/590** |

Surfaces: AI / writeback drawer, settings (model packs / hw codec / subscription), audio loudness drawer, captions, timeline/clip/ruler chrome, hub routes, live caption, inspector tab actions (基础/动效/调色/混音/动态字幕), render-queue delivery/bake/filtergraph, media-pane proxy/health, settings Phase7 model/handoff.

**Flutter execution (required by t425u; OOM-safe):**

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 15); do
  flutter test test/commercial/commercial_ui_interactive_0614_${i}_linux_test.dart
done
```

Result: **590/590 All tests passed!** (sequential; not a single multi-file invocation)

Runtime fixes before green: missing `StudioDesktopRoute` import (file 6); reclassify mis-mounted “queue” cases that live in media pane / 基础 / 混音 / 动态字幕 / settings (files 10–12, 15).

### Remaining designed interactive gaps (honest)

- Interpolated Keys that need richer seeded session data (dynamic media/clip/mixer ids)
- AI action / writeback surfaces gated on capability availability
- Broader caption import/export format matrix
- Web / Android interactive floors still **0**
- Still ~8425 interactive UI gap to Linux floor 10000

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
| Catalog gapToFloor | 95 |
| Interactive UI gapToFloor | 8425 |

## Consequences

- Further floor progress under t424u must add distinct visual interaction scenarios and **run** them (t425u) before commit — prefer one-file-at-a-time when suites are large.
- Report `coveredInteractiveUi` alongside catalog covered for honesty.
