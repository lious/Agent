# ADR 0613 — Linux visual interactive UI coverage (t424u + t425u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `389c946c` (ADR 0612)
- **Owner bars**: t421u + t422u + t423u + t424u + **t425u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u / t425u steer

Coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the Linux desktop workbench — not interface-only / API-probe asserts.

**t425u**: every new interactive `testWidgets` file **must** be executed with `flutter test` on Linux **before** commit. Unrun tests must not be committed. Pattern: write a slice → run → only then expand; commit only after green.

API-only rows remain catalog secondary evidence and must not be claimed as UI coverage. `densityBarMet` stays **false** until honest `coveredInteractiveUi` meets the per-platform floor.

### Inventory honesty (Linux, after 0613)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui | **985** |
| session_api_no_widgets | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox** | **9315** |
| **coveredInteractiveUi** | **985** |
| interactiveUiGapToFloor (10000) | **9015** |

### New interactive UI slice (+473, executed)

Glob: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0613*_linux_test.dart` (files `_1` … `_13`).

Breakdown:

1. **66** remaining inspector tab presets (动效 / 调色 / 混音)
2. **65** render-queue delivery/finisher presets (`pro-render-queue` then chip tap)
3. **148** tab action / title / note interactions after `pro-tab-*`
4. **120** queue plan/run/title/note interactions
5. **74** hub route, drawer-body, settings-entry, rail-search, ruler scrub, clip→tab flows

**Flutter execution (required by t425u):**

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
flutter test test/commercial/commercial_ui_interactive_0613_{1..13}_linux_test.dart
```

Result: **473/473 All tests passed!**

### Remaining designed interactive gaps (honest)

- Interpolated Keys that need richer seeded session data (dynamic media/clip/mixer ids)
- AI action / writeback surfaces gated on capability availability
- Broader caption import/export format matrix
- Web / Android interactive floors still **0**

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
| Catalog gapToFloor | 685 |
| Interactive UI gapToFloor | 9015 |

## Consequences

- Further floor progress under t424u must add distinct visual interaction scenarios and **run** them (t425u) before commit.
- Report `coveredInteractiveUi` alongside catalog covered for honesty.
