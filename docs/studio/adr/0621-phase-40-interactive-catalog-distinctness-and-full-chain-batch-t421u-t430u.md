# ADR 0621 — Distinctness audit of remaining catalog, then multi-platform full-chain batch

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `dab962bd` (ADR 0620)
- **Owner bars**: t421u–t430u (honesty: **t421u** distinctness, **t426u** full-chain, **t428u** re-run unfit, **t429u** catalog-first, **t430u** six platforms)
- **Counting**: v5 + full-chain + t430u + **ADR0621 distinctness**
- **densityBarMet**: **false**
- **Formal gates**: unmarked

## Context

After ADR 0620 honesty purge, **868** designed rows remained. Parent remaining concern:

| Signal | Approx |
| --- | ---: |
| `prefab.*` per-asset card/apply | ~351 |
| hub `draft-demo-1/2` (+ `draft-0618-*`) action clones | 40 (8 drafts × 5 actions) |
| vague asserts ("visible effect" / "state changes") | ~28–52 |

## Decision

1. **Collapse parameter-only prefab rows**: keep **one** scenario per `card.select|apply` × asset-kind (`lut`, `sticker`, `caption.style`, `transition`, `look`, `play-prop`, `play-scene`). Per-asset id is not a distinct product contract unless outcome differs (none documented).
2. **Collapse look chips**: one per `look.selectChip|role|expression|outfit`.
3. **Collapse subcategory filters**: one `prefab.subcategory.filter` representative.
4. **Collapse hub draft-id clones**: one per `openDraft|duplicateDraft|renameDraft|searchDraft|deleteDraftConfirm` (representative `draft-demo-1`).
5. **Vague asserts**: rewrite to concrete Key/state when salvageable; else demote `vague_assert`.
6. **Do not add template volume** to chase 10000.
7. **Implement modest kept batch** as executable full-chain tests (data→logic→UI→response).
8. **Six platforms**: linux/web execute when green; android/ios/windows/macos get adapter bindings only (no emulator reinstall).

## Distinctness counts

| Metric | Value |
| --- | ---: |
| Before designed unique (0620) | **868** |
| After designed unique | **488** |
| Demoted this ADR | **380** (`param_asset_clone` 356, `vague_assert` 24) |
| Vague rewritten to concrete | **33** (incl. restored `hub.tool.open.captions`, `prefab.chrome.categoryAll`) |

Designed full-chain per platform (appliesTo):

| Platform | Designed before | Designed after | Gap to design (10000) | Executed full-chain |
| --- | ---: | ---: | ---: | ---: |
| linux | 868 | **488** | 9512 | **37** |
| windows | 865 | **485** | 9515 | 0 |
| macos | 865 | **485** | 9515 | 0 |
| web | 607 | **231** | 9769 | **11** |
| android | 130 | **95** | 9905 | 0 |
| ios | 130 | **95** | 9905 | 0 |

## Execution

| Command | Result |
| --- | --- |
| `flutter test test/commercial/catalog_scenario_pilot_0619_linux_test.dart` | **23/23** |
| `flutter test test/commercial/catalog_scenario_0621_linux_test.dart` | **14/14** |
| `flutter test test/commercial/catalog_scenario_0621_web_test.dart` | **11/11** (webDesktop `kindOverride`; asserts `creation-hub-web-banner` / IndexedDB label on hub) |

Linux executed scenarioIds = 0619 pilot (23) ∪ 0621 batch (14) = **37**.  
Web executed = 0621 web batch (**11**).  
Android/iOS/Windows/macOS: bound in `catalog_scenario_platform_adapters_0621.dart` — **not** marked executed (emulator removed / no host).

## Artifacts

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`
- Audit: `tools/3platform/audit_interactive_catalog_0621.py`
- Evidence: `docs/implementation/evidence/phase40-interactive-catalog-0621/`
- Inventory: `tools/3platform/phase40-distinct-coverage-inventory.json` (`slice0621`)

## Consequences

- ADR 0620 designed=868 claim for floor math is **superseded** by 488 after distinctness collapse.
- Prefab per-asset and draft-id parameter grids do not count toward designed or interactive floors.
- densityBarMet remains **false**; formal gates unmarked; T-4 never done.
