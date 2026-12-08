# ADR 0617 — Linux visual interactive UI coverage (t424u + t425u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `f58c6e04` (ADR 0616)
- **Owner bars**: t421u + t422u + t423u + t424u + **t425u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u / t425u steer

Coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the Linux desktop workbench — not interface-only / API-probe asserts.

**t425u**: every new interactive `testWidgets` file **must** be executed with `flutter test` on Linux **before** commit. Unrun tests must not be committed. Pattern: write a slice → run **one file at a time** (frontend_server OOM if compiling huge batches) → only then expand; commit only after green.

API-only rows remain catalog secondary evidence and must not be claimed as UI coverage. `densityBarMet` stays **false** until honest `coveredInteractiveUi` meets the per-platform floor.

### Inventory honesty (Linux, after 0617)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui | **3232** |
| session_api_no_widgets | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox** | **11562** |
| **coveredInteractiveUi** | **3232** |
| interactiveUiGapToFloor (10000) | **6768** |

### New interactive UI slice (+560, executed one-file-at-a-time)

Glob: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0617_{1..14}_linux_test.dart` + `commercial_ui_interactive_0617_helpers.dart`.

Breakdown (executed):

| File | Pass |
| --- | ---: |
| `_1` … `_14` | 40 each |
| **Total** | **560/560** |

Surfaces (distinct from 0611–0616 Keys/flows where honest):

- Model-pack drawer: `model-pack-row|install-{whisper,demucs,realesrgan,kokoro,cosyvoice,mobilesam,sam2.1,birefnet,lama,qwen3,acestep,yue2,v017}` + capability rows + license/disk banners + follow-ups
- Collab chrome follows: `collab-lease-{status,toggle}`, `collab-revision`, `collab-pending-count`, `collab-last-{error,outcome,audit}` with scrub/type/pro-tab/drawer/settings
- Drawer switch matrix focused on pack↔collab/ai/loudness/qa/hw/preview/hdr/locale/compliance/subscription/cloud
- Timeline seeds `p40-ui-0617-*` media/clip/filmstrip Keys
- Settings/export/clipboard/transport/untapped caption+AI writeback Keys with 0617 follow-ups
- Hub drafts `draft-0617-a..f` menus/rename/search; AI typed prompts under Unavailable stubs

**Flutter execution (required by t425u; OOM-safe):**

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
for i in $(seq 1 14); do
  flutter test test/commercial/commercial_ui_interactive_0617_${i}_linux_test.dart
done
```

Result: **560/560 All tests passed!** (sequential; not a single multi-file invocation)

### Remaining designed interactive gaps (honest)

- Collab conflict **rows** still need product-seeded remote proposals (panel chrome covered; conflict-row-$id soft when absent)
- Model-pack pause/resume/progress richer when transfer delegate active (install/row/capability tapped under default catalog)
- Cue id Keys still sparse without caption cue seed in DesktopWorkbenchSession
- AI action / writeback when real model packs available (still Unavailable stubs here)
- Web / Android interactive floors still **0**
- Still ~6768 interactive UI gap to Linux floor 10000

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
| Interactive UI gapToFloor | 6768 |

## Consequences

- Further floor progress under t424u must add distinct visual interaction scenarios and **run** them (t425u) before commit — prefer one-file-at-a-time when suites are large.
- Report `coveredInteractiveUi` alongside catalog covered for honesty.
