# ADR 0616 — Linux visual interactive UI coverage (t424u + t425u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `efc6f094` (ADR 0615)
- **Owner bars**: t421u + t422u + t423u + t424u + **t425u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u / t425u steer

Coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the Linux desktop workbench — not interface-only / API-probe asserts.

**t425u**: every new interactive `testWidgets` file **must** be executed with `flutter test` on Linux **before** commit. Unrun tests must not be committed. Pattern: write a slice → run **one file at a time** (frontend_server OOM if compiling huge batches) → only then expand; commit only after green.

API-only rows remain catalog secondary evidence and must not be claimed as UI coverage. `densityBarMet` stays **false** until honest `coveredInteractiveUi` meets the per-platform floor.

### Inventory honesty (Linux, after 0616)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui | **2672** |
| session_api_no_widgets | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox** | **11002** |
| **coveredInteractiveUi** | **2672** |
| interactiveUiGapToFloor (10000) | **7328** |

### New interactive UI slice (+553, executed one-file-at-a-time)

Glob: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0616_{1..14}_linux_test.dart` + `commercial_ui_interactive_0616_helpers.dart`.

Breakdown (executed):

| File | Pass |
| --- | ---: |
| `_1` … `_13` | 40 each |
| `_14` | 33 |
| **Total** | **553/553** |

Surfaces (distinct from 0611–0615 Keys/flows where honest):

- Richer mixer seeds via `pro-tab-混音`: `p12-bus-mute|solo-{dialog,music,sfx,master}` + follow-ups (scrub/type/media/pro-tab/drawer)
- `p12-loudness-preset-{ebu-r128,atsc-a85,youtube,apple-podcasts,short-video-vertical}` + mix-run/settings
- Loudness drawer: `loudness-preset-{youtube-web,podcast-mobile,ebu-r128}`, `loudness-ceiling-{-0.5,-1.0,-2.0}` + measure/normalize/preview/undo
- Seeded drafts controller: `creation-hub-draft-{draft-demo-1,draft-demo-2,draft-0616-a..e}` + menus/rename/search
- Marker seed via `toggleMarker` + soft marker chrome / settings path
- Timeline `workbench-clip-*` + `filmstrip-*` + pro-tab matrix; media-entry-p40-ui-0616-*
- Caption under stubs with scrub/rail follow-ups; AI gated row/preflight/run + typed prompts under Unavailable stubs
- Drawer open/switch across `EditingBayPanelId`; settings/export/hub/transport/type pads

**Flutter execution (required by t425u; OOM-safe):**

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 14); do
  flutter test test/commercial/commercial_ui_interactive_0616_${i}_linux_test.dart
done
```

Result: **553/553 All tests passed!** (sequential; not a single multi-file invocation)

### Remaining designed interactive gaps (honest)

- Deeper interpolated Keys still needing richer product state (collab conflict rows, model-pack install rows, cue ids)
- AI action / writeback when real model packs available (still Unavailable stubs here)
- Web / Android interactive floors still **0**
- Still ~7328 interactive UI gap to Linux floor 10000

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
| Interactive UI gapToFloor | 7328 |

## Consequences

- Further floor progress under t424u must add distinct visual interaction scenarios and **run** them (t425u) before commit — prefer one-file-at-a-time when suites are large.
- Report `coveredInteractiveUi` alongside catalog covered for honesty.
