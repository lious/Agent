# Phase 40 interactive catalog adapters (ADR 0619 / t429u / t430u)

Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`  
Schema: `studio.phase40.interactiveScenarioCatalog.v1.1`

## Full platform set (exactly six)

`ios` · `android` · `windows` · `linux` · `macos` · `web`

- Floor **≥10000 executed full-chain** is **per platform**, not a sum.
- Adapters **share `scenarioId`**.
- Assert the **platform’s** `platforms.<os>.uiDisplay` / `interactionResponse` (and optional data/logic overrides). Fall back to `shared.*` only when the platform entry omits a field but `applies: true`.

## Counting rule (t430u)

- One `scenarioId` with `appliesTo: [linux, web, …]` counts **once per listed platform** toward that platform’s *designed* total.
- Do **not** mint ×6 scenarioIds for presentation-only UX differences — put those in `platforms.*`.
- Mint a new `scenarioId` only when the **product contract** (data/logic outcome) differs.

## Matrix

| Platform | Runner | Harness / stub | Status |
| --- | --- | --- | --- |
| linux | `flutter testWidgets` | `packages/studio_editor_ui/test/commercial/catalog_scenario_linux_harness.dart` + pilot | reference |
| web | testWidgets / integration_test (Chrome) | `web_catalog_runner_stub.md` | stub |
| android | integration_test / flutter drive | `android_catalog_runner_stub.md` | stub |
| ios | integration_test (sim/device) | `ios_catalog_runner_stub.md` | stub |
| windows | flutter testWidgets desktop | `windows_catalog_runner_stub.md` | stub |
| macos | flutter testWidgets desktop | `macos_catalog_runner_stub.md` | stub |

`densityBarMet=false`. Formal gates unmarked. Legacy 0611–0617 softInteract remains demoted.
