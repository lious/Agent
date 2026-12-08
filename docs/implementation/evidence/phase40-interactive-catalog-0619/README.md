# phase40 interactive catalog growth + six-platform adapters (ADR 0619 / t429u / t430u)

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`
- Schema: `studio.phase40.interactiveScenarioCatalog.v1.1` (`shared` + `platforms.<os>`)
- Unique designed scenarioIds: **1687** (+701 vs ADR 0618)
- Designed/platform (approx): linux 1687, windows/macos 1684, web 693, android/ios 179
- Gap to design/platform: see catalog `honesty.gapToDesignPerPlatform`
- Linux pilot: **23/23** `catalog_scenario_pilot_0619_linux_test.dart`
- Adapters: `tools/3platform/adapters/` (all six platforms stubbed; linux reference)
- densityBarMet: **false**; formal gates unmarked
- t430u: floors per ios/android/windows/linux/macos/web; platform-specific uiDisplay/interactionResponse
