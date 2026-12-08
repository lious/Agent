# windows catalog runner stub (ADR 0619 / t430u)

- **Platform**: `windows`
- **Catalog**: `tools/3platform/phase40-interactive-scenario-catalog.json` (schema v1.1)
- **Runner**: flutter testWidgets (Windows desktop)
- **Contract**: For each `scenarioId` where `platforms.windows.applies == true`, implement full-chain:
  1. Arrange `shared.data` (or `platforms.windows.data` override)
  2. Act `shared.logic` (or platform logic override)
  3. Assert `platforms.windows.uiDisplay`
  4. Assert `platforms.windows.interactionResponse`
- **Notes**: Desktop shell parity with linux/macos. Assert platforms.windows.*. Pointer/keyboard chrome.
- **Status**: stub — no executed full-chain credit until green runs are recorded per scenarioId
- **Forbidden**: softInteract / Key-exists-only; inventing ×6 scenarioIds for chrome-only differences; claiming densityBar / formal gates / I-010 / I-023 / store / paid

## ADR 0621
- Bound scenarioIds: see `packages/studio_editor_ui/test/commercial/catalog_scenario_platform_adapters_0621.dart`
- Executed full-chain this ADR: no — harness only; do not credit
