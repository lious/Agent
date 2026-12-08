# ios catalog runner stub (ADR 0619 / t430u)

- **Platform**: `ios`
- **Catalog**: `tools/3platform/phase40-interactive-scenario-catalog.json` (schema v1.1)
- **Runner**: integration_test on iOS Simulator or device
- **Contract**: For each `scenarioId` where `platforms.ios.applies == true`, implement full-chain:
  1. Arrange `shared.data` (or `platforms.ios.data` override)
  2. Act `shared.logic` (or platform logic override)
  3. Assert `platforms.ios.uiDisplay`
  4. Assert `platforms.ios.interactionResponse`
- **Notes**: Assert platforms.ios.* (nav chrome / share sheet). Share scenarioIds with android where applies; do not duplicate scenarioIds for chrome-only diffs.
- **Status**: stub — no executed full-chain credit until green runs are recorded per scenarioId
- **Forbidden**: softInteract / Key-exists-only; inventing ×6 scenarioIds for chrome-only differences; claiming densityBar / formal gates / I-010 / I-023 / store / paid

## ADR 0621
- Bound scenarioIds: see `packages/studio_editor_ui/test/commercial/catalog_scenario_platform_adapters_0621.dart`
- Executed full-chain this ADR: no — harness only; do not credit
