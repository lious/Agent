# ADR 0612 — Linux visual interactive UI coverage (t424u + t425u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `36e363d8` (ADR 0611)
- **Owner bars**: t421u + t422u + t423u + t424u + **t425u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u / t425u steer

Coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the Linux desktop workbench — not interface-only / API-probe asserts.

**t425u**: every new interactive `testWidgets` file **must** be executed with `flutter test` on Linux **before** commit. Unrun tests must not be committed.

API-only rows remain catalog secondary evidence and must not be claimed as UI coverage. `densityBarMet` stays **false** until honest `coveredInteractiveUi` meets the per-platform floor.

### Inventory honesty (Linux, after 0612)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui | **512** |
| session_api_no_widgets | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox** | **8842** |
| **coveredInteractiveUi** | **512** |
| interactiveUiGapToFloor (10000) | **9488** |

### New interactive UI slice (+355, executed)

Glob: `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0612*_linux_test.dart` (files `_1` … `_10`).

Breakdown:

1. **101** inspector action controls (plan/run/preview/compile/… after `pro-tab-*`)
2. **79** panel `*-title` visibility after tab open + `ensureVisible`
3. **60** chrome flows (drawer, settings entries, pro-mode, transport, rail search, ruler scrub, clip→tab)
4. **115** concrete `*-preset-*` chip taps

**Flutter execution (required by t425u):**

```bash
source tools/3platform/env.sh
cd packages/studio_editor_ui
flutter test test/commercial/commercial_ui_interactive_0612_{1..10}_linux_test.dart
```

Result: **355/355 All tests passed!**

### Forbidden (unchanged)

- isNotNull-only / toString-only / catalog-id string shape
- package allowlists / param megas / enum·Key scrapes
- API probes labeled as interactive UI
- Claiming density bar met / 真机 / store / paid / I-010 / I-023 / XD formal

### Bars

| Metric | Value |
| --- | --- |
| Linux densityBarMet | **false** |
| Formal gates | **unmarked** |
| Catalog gapToFloor | 1158 |
| Interactive UI gapToFloor | 9488 |

## Consequences

- Further floor progress under t424u must add distinct visual interaction scenarios and **run** them (t425u) before commit.
- Report `coveredInteractiveUi` alongside catalog covered for honesty.
