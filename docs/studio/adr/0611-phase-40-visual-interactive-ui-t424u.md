# ADR 0611 — Visual interactive UI coverage (t424u) under counting v5

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `2054307e` (ADR 0610)
- **Owner bars**: t421u + t422u + t423u + **t424u**
- **Counting**: **v5** (product contract; no tautologies/allowlists/megas)

## Decision

### t424u steer

User: coverage must be **visual interactive UI tests** — real clicks, typing, panel switching on the workbench — not interface-only / API-probe asserts.

API-only rows remain in the catalog as **secondary** evidence. They **must not** be claimed as UI coverage. `densityBarMet` stays **false** until honest **interactive UI** distinct count meets the per-platform floor (or an explicit `coveredInteractiveUi` metric does).

### Inventory honesty (Linux, after 0611)

| Class | Approx covered rows |
| --- | ---: |
| interactive_ui (testWidgets / commercial UI interaction suites) | **157** |
| session_api_no_widgets (DesktopWorkbenchSession unit paths) | 131 |
| api_unit_existing | 5575 |
| api_exc | 1734 |
| api_behavior / probes | 256 |
| ui_package_noninteractive_or_mixed | 634 |
| **Catalog coveredDistinctApprox (all classes)** | **8487** |
| **coveredInteractiveUi** | **157** |
| interactiveUiGapToFloor (10000) | **9843** |

Dropped: API/probe `commercial_distinct_v5_0611_behavior_*` WIP (not toward t424u bar).

### New interactive UI slice

- `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0611_linux_test.dart`
- `packages/studio_editor_ui/test/commercial/commercial_ui_interactive_0611_2_linux_test.dart`
- **+50** `testWidgets` (all pass under `flutter test`)

**Assert styles used (samples):**

1. `pumpWidget(StudioDesktopShellApp … workbench)` then `pumpAndSettle`
2. Tap `pro-tab-*` / `workbench-drawer-tab-*` → assert `session.professional.inspectorTab` / `drawerTool` + Key still present
3. `enterText` on `workbench-rail-search` → assert `railQuery` + results/empty Keys
4. Tap `workbench-clip-clip-v1` → assert clip `selected`
5. Ruler `tapAt` scrub → assert `playheadUs` advances
6. Settings open/close via `workbench-settings` / `settings-close` / `settings-entry-*` → assert capability center Keys + `settingsOpen`
7. Multi-step: select → scrub → `分割` → clip count grows; render-queue bake/enqueue/run when Keys present

### Forbidden (unchanged)

- isNotNull-only / toString-only / catalog-id string shape
- package allowlists / param megas / enum·Key scrapes
- “construct type and stop” API probes as UI evidence

### Bars

| Metric | Value |
| --- | --- |
| Linux densityBarMet | **false** |
| Formal gates | **unmarked** |
| Catalog gapToFloor | 1513 |
| Interactive UI gapToFloor | 9843 |

## Consequences

- Further floor progress under t424u must add **distinct visual interaction scenarios**, not more API/probe 1:1 catalogs.
- Catalog `coveredDistinctApprox` may grow from EXISTING rows for new UI tests; report **`coveredInteractiveUi`** alongside for honesty.
