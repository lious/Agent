# web catalog runner stub (ADR 0619 / t430u)

- **Platform**: `web`
- **Catalog**: `tools/3platform/phase40-interactive-scenario-catalog.json` (schema v1.1)
- **Runner**: flutter testWidgets / integration_test (Chrome)
- **Contract**: For each `scenarioId` where `platforms.web.applies == true`, implement full-chain:
  1. Arrange `shared.data` (or `platforms.web.data` override)
  2. Act `shared.logic` (or platform logic override)
  3. Assert `platforms.web.uiDisplay`
  4. Assert `platforms.web.interactionResponse`
- **Notes**: Assert platforms.web.*; honor creation-hub-web-banner; encode/download via browser blob/OPFS when wired — not desktop FS dialogs.
- **Status**: stub — no executed full-chain credit until green runs are recorded per scenarioId
- **Forbidden**: softInteract / Key-exists-only; inventing ×6 scenarioIds for chrome-only differences; claiming densityBar / formal gates / I-010 / I-023 / store / paid

## ADR 0621
- Bound scenarioIds: see `packages/studio_editor_ui/test/commercial/catalog_scenario_platform_adapters_0621.dart`
- Executed full-chain this ADR: yes (webDesktop kindOverride widget tests)
