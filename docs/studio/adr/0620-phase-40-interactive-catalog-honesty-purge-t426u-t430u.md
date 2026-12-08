# ADR 0620 — Honesty purge of interactive scenario catalog (t426u / t428u / t429u / t430u)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `efafc217` (ADR 0619 tip before this purge)
- **Owner bars**: t421u–t430u (honesty: **t426u** full-chain, **t428u** re-run unfit, **t429u** catalog-first, **t430u** six platforms)
- **Counting**: v5 + full-chain + t430u + **ADR0620 honesty**
- **densityBarMet**: **false**
- **Formal gates**: unmarked

## Context

Parent audit of `tools/3platform/phase40-interactive-scenario-catalog.json` found the claimed **1687** unique designed scenarios were **not** honest full-chain design:

| Signal | Approx count (pre-purge) |
| --- | ---: |
| Distinct Key surface / key scrape | ~715–747 |
| Escape-hatch response (`or control disabled with honest unavailable reason`) | ~747–764 |
| Display-only taps (title/note/badge/warnings/status) | ~179–189 |
| Collab `prop-catalog-NN` index clones | ~47–50 |
| Generic `\| mobile:` pasted suffix | many mobile applies |
| Identical desktop ui/response without shared-shell note | 1684/1687 |

Catalog honesty also said `executedFullChainCount=0` while inventory linux `coveredInteractiveUi=23`. Reconciled: Linux pilot `catalog_scenario_pilot_0619_linux_test.dart` is the executed set (**23**).

## Decision

1. **Reclassify** every scenario: `classification=fullChainDesigned` vs `demoted` (with `demotionReasons`).
2. **Remove demoted from designed counts**. Demoted rows remain in the JSON for audit (`status=demoted`) but do not count toward designed/platform floors.
3. **Rewrite salvageable** rows: concrete `shared.{data,logic,uiDisplay,interactionResponse}`; no escape hatch unless the scenario contract *is* the unavailable state (none kept that way in this purge).
4. **t430u platform chrome**: six platforms ios/android/windows/linux/macos/web. Mobile/web overrides name real product chrome from `StudioPlatformUxProfile` (`creation-hub-bottom-nav`, IndexedDB draft banner, Meta vs Ctrl, pointer splitters, large touch CTAs). Desktop linux/windows/macos may share asserts only with explicit `sharedDesktopShellNote` (product shares `desktop-workbench-shell`).
5. **Collab clones**: keep one representative per distinct action — `collab.conflict.acceptLocal`, `acceptRemote`, `rebase`. Numbered `prop-catalog-NN` / `prop-catalog-rb-NN` demoted (same product contract). Documented in catalog `honesty.purge.collabClonePolicy`.
6. **Do not grow volume** with new template rows in this ADR.

## Honesty counts (after purge)

| Metric | Value |
| --- | ---: |
| Before unique claimed | 1687 |
| After fullChainDesigned unique | **868** |
| Demoted | **819** |

Demoted breakdown (a row may carry multiple reasons):

| Reason | Count |
| --- | ---: |
| escape_hatch_assert | 764 |
| key_scrape | 747 |
| display_only_tap | 189 |
| param_index_clone | 47 |

Designed full-chain per platform (appliesTo):

| Platform | Designed | Gap to design (10000) | Executed full-chain |
| --- | ---: | ---: | ---: |
| linux | 868 | 9132 | **23** |
| windows | 865 | 9135 | 0 |
| macos | 865 | 9135 | 0 |
| web | 607 | 9393 | 0 |
| android | 130 | 9870 | 0 |
| ios | 130 | 9870 | 0 |

`densityBarMet=false`. Cannot invent fluff to hit 10000/platform.

## Execution

- Reconfirmed Linux pilot: `flutter test test/commercial/catalog_scenario_pilot_0619_linux_test.dart` → **23/23 All tests passed**.
- Purge script: `tools/3platform/purge_interactive_catalog_0620.py`
- Evidence: `docs/implementation/evidence/phase40-interactive-catalog-0620/`

## Consequences

- Prior ADR 0619 designed=1687 claim is **revoked** for floor math; use 868 fullChainDesigned.
- Legacy 0611–0617 softInteract suites remain demoted.
- Next growth must mine real product contracts (no Key-scrape / escape-hatch templates) and implement adapters per platform against the same scenarioIds.
