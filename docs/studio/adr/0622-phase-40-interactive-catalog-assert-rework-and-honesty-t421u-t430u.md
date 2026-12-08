# ADR 0622 — Rework weak executed catalog tests and align honesty (t421/t425/t426/t428/t430)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `6247b350` (ADR 0621)
- **Owner bars**: t421u, t425u, t426u, t428u, t430u
- **Counting**: v5 + full-chain + t430u + ADR0622 honesty rework
- **densityBarMet**: **false**
- **Formal gates**: unmarked
- **T-4**: never done
- **Android emulator**: not reinstalled

## Context

Parent review of ADR 0621:

1. Catalog honesty header still claimed designed=868 / linux executed=23 while status counts were 488 designed and linux 37 — misaligned.
2. Pilot looped five `timeline.scrubRuler.*` fractions — parameter variation (t421u).
3. `settings.a11y.selectLocale.en|.ar` and `settings.compliance.selectRegion.us` only asserted the tapped Key still `findsWidgets` — not selection response.
4. Web file pumped `StudioPlatformUxKind.webDesktop` in the VM widget tester — **not** browser/Web runtime.
5. Some hub tool asserts used OR (`drawerTool == X || panel visible`) — weaker path.

## Decision

1. **Demote** scrub fraction clones `nearStart|firstQuarter|thirdQuarter|nearEnd` from designed **and** executed; keep **one** `timeline.scrubRuler.mid`.
2. **Rewrite** locale/region tests to assert visible selected UI + Directionality / Region policy readout (round-trip off default where needed).
3. **Require both** `session.drawerTool` **and** concrete panel Key for hub tool opens (no OR).
4. **Web executed = 0** unless `--platform chrome` (or equivalent) is green; label the 11 VM pumps as `webChromeWidgetSimulation`.
5. **Align** catalog honesty header with status=`designed` counts and honest executed flags.
6. **Implement** additional kept designed scenarios on Linux as real full-chain tests (no template catalog volume).

## Results

| Metric | Value |
| --- | ---: |
| Designed unique (after scrub demote) | **484** |
| Demoted scrub fraction clones | **4** |
| Linux executed full-chain | **61** (= 19 pilot + 14 0621 + 28 0622) |
| Web runtime executed | **0** |
| Web chrome widget simulation (not counted) | **11** |
| densityBarMet | **false** |

Designed full-chain per platform:

| Platform | Designed | Gap to 10000 | Executed full-chain |
| --- | ---: | ---: | ---: |
| linux | 484 | 9516 | **61** |
| windows | 481 | 9519 | 0 |
| macos | 481 | 9519 | 0 |
| web | 227 | 9773 | **0** (11 simulation) |
| android | 95 | 9905 | 0 |
| ios | 95 | 9905 | 0 |

## Flutter commands (executed)

| Command | Result |
| --- | --- |
| `flutter test test/commercial/catalog_scenario_pilot_0619_linux_test.dart` | **19/19** |
| `flutter test test/commercial/catalog_scenario_0621_linux_test.dart` | **14/14** |
| `flutter test test/commercial/catalog_scenario_0622_linux_test.dart` | **28/28** |

## Demoted / rewritten

- Demoted executed+designed: `timeline.scrubRuler.nearStart|firstQuarter|thirdQuarter|nearEnd`
- Rewritten asserts: `settings.a11y.selectLocale.en|.ar`, `settings.compliance.selectRegion.us`, hub tool opens (captions/audio/erase/hdr)
- Web credit revoked: 11 scenarioIds → simulation label only

## Artifacts

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`
- Rework script: `tools/3platform/rework_interactive_catalog_0622.py`
- Tests: `catalog_scenario_pilot_0619_linux_test.dart`, `catalog_scenario_0621_*`, `catalog_scenario_0622_linux_test.dart`
- Evidence: `docs/implementation/evidence/phase40-interactive-catalog-0622/`
- Inventory: `tools/3platform/phase40-distinct-coverage-inventory.json` (`slice0622`)

## Consequences

- ADR 0621 web executed=11 claim is **revoked** for Web runtime accounting.
- Honesty header now matches status counts (designed=484).
- densityBarMet remains false; formal gates unmarked; six-platform floors still unmet without new product surfaces.
