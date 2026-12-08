# ADR 0618 — Cross-platform visual interactive scenario catalog first (t429u)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `be45ff92` (ADR 0617)
- **Owner bars**: t421u–t423u + **t424u** + **t425u** + **t426u** + **t428u** + **t429u**
- **Counting**: v5 + **full-chain only** for interactive floor

## Decision

### Catalog-first (t429u)

Stop stacking per-platform shallow Key-tap suites as the main deliverable.

1. Maintain a **machine-readable cross-platform catalog**:
   `tools/3platform/phase40-interactive-scenario-catalog.json` (schema `studio.phase40.interactiveScenarioCatalog.v1`).
2. Every scenario has stable `scenarioId`, `featureArea`, intended `platforms`, and full-chain fields:
   **data**, **logic**, **uiDisplay**, **interactionResponse**, plus `distinctness` notes.
3. Platform adapters (Linux `testWidgets`, Web, Android, …) **share scenarioIds**. Implementation may lag; the catalog is the contract.
4. `coveredInteractiveUi` means **executed full-chain catalog scenarios** only. SoftInteract / Key-exists / title-only / tap-without-state+UI outcome **do not count**.

### Designed-now honesty

| Metric | Value |
| --- | ---: |
| Designed catalog scenarios | **986** |
| Floor per platform | 10000 |
| Gap to design (per platform) | **9014** |
| densityBarMet | **false** |
| Formal gates | unmarked |

Designed rows are grounded in real `studio_editor_ui` Keys / official pack ids / drawer+settings entries / AI capabilities. **No param-mega fluff** to fake 10000. Remaining gap must come from additional real product surfaces and deeper official flows (see catalog `honesty.growthPlan`).

### Legacy audit (0611–0617)

| Metric | Approx |
| --- | ---: |
| Legacy interactive `testWidgets` | 3125 |
| Shallow (heuristic) | 3074 |
| Full-chain (heuristic) | 51 |
| Prior claimed `coveredInteractiveUi` | 3232 |
| **Honest floor credit now** | **0** (pending catalog implementation + flutter green per platform) |

Action: demote 0611–0617 from the interactive floor; rewrite against catalog `scenarioId`s (or delete later with owner approval). Do not treat prior softInteract volume as progress under t426u/t428u/t429u.

### Adapter matrix (sketch)

| Platform | Runner | Harness | Status |
| --- | --- | --- | --- |
| linux | flutter testWidgets | StudioDesktopShellApp linuxDesktop | reference adapter planned |
| web | testWidgets / integration_test | Web / desktop shell | stub |
| android | integration_test | compact + workbench | stub |
| ios / windows / macos | platform runners | desktop/mobile shell | stub |

### Product wiring retained for future adapters

`ShellPanelControllers` now wires `EditorModelPackTransferController` into `ModelPackManagerPanel`, injectable via `StudioDesktopShellApp.packTransferDelegate`. Required for catalog model-pack pause/resume/progress scenarios on desktop.

### Forbidden

- Counting Key-tap / softInteract as interactive floor
- Param megas / integer-only scenario clones without distinct product contract
- Claiming density bar / formal gates / 真机 / store / paid / I-010 / I-023
- Per-platform reinvented scenario lists that diverge from the catalog

## Consequences

- Next work implements catalog scenarios via adapters, starting with a **small Linux pilot** (handful of scenarioIds), then Web/Android in parallel against the same IDs.
- Inventory reports `designedScenarioCount`, `coveredInteractiveUi` (executed full-chain), and `interactiveUiGapToFloor` separately from catalog secondary totals.
- Unfinished mid-0618 shallow volume was discarded in favor of this catalog commit.
