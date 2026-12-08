# ADR 0623 — Interactive scenario catalog design-complete (t431u / t429)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `88eaa6f3` (ADR 0622)
- **Owner bars**: t421u, t426u, t428u, t429u, t430u, **t431u**
- **Mode**: **design only — execution NOT resumed**
- **densityBarMet**: **false**
- **Formal gates**: unmarked
- **T-4**: never done
- **Android emulator**: not reinstalled
- **Large toolchains**: not downloaded

## Context

t429 agreed: finish the cross-platform scenario catalog design first, then implement/execute on six platforms.

t431u: execution had started too early. Stop running/implementing cases until design is complete.

## Decision

1. **Stop execution** for this ADR. No `flutter test`, no new testWidgets batches, no chrome runs committed.
2. **Finish catalog design** in `tools/3platform/phase40-interactive-scenario-catalog.json` for ios / android / windows / linux / macos / web.
3. Every kept (`status=designed`) scenario must carry full-chain **data / logic / uiDisplay / interactionResponse**, with per-platform UI/response overlays where the product differs (mobileCompact, web banner/handoff, desktop parity).
4. **Demote** remaining parameter clones and duplicate entry-paths (t421u / parent review):
   - `shell.editingBay.open.*` drawer-path duplicates of `drawer.open.*`
   - `shell.editingBay.open.*` settings-path duplicates of `settings.open.*`
   - `settings.close.after.*` keep one (`modelPacks`); demote other entry variants
   - combinatorial `drawer.switch.*` matrix → keep representative ring
   - model-pack id clones → keep one representative pack id
   - pro preset strength clones → keep `report_only` + one representative per family
   - media entry id clones → keep one video + one audio
   - mismatched `pro.tab.select.*` ids that do not match mounted ChoiceChip labels
5. **Add** only real distinct scenarios grounded in stable `studio_editor_ui` Keys (phase primary runners, loudness/erase/HDR/preview3d controls, compliance, media-bin, captions/markers, hw-codec, export queue run, web handoff, corrected pro tabs, mobile compact focus).
6. **Do not invent fluff** to hit 10000/platform. Document missing product surfaces and remaining design gap.

## Results

| Metric | Value |
| --- | ---: |
| Unique designed (after honesty demote + real additions) | **364** |
| Additions this ADR | **60** |
| Demotes this ADR | **180** (see evidence demoteCounts) |
| densityBarMet | **false** |
| Execution resumed | **false** |

### Designed full-chain per platform

| Platform | Designed | Gap to 10000 | Executed full-chain |
| --- | ---: | ---: | ---: |
| linux | 363 | 9637 | 49 (recount only; no new runs) |
| windows | 357 | 9643 | 0 |
| macos | 357 | 9643 | 0 |
| web | 216 | 9784 | 0 |
| android | 95 | 9905 | 0 |
| ios | 95 | 9905 | 0 |

Linux executed recount removes prior false credit for demoted editingBay / settings.close duplicates; **no flutter commands were run in this ADR**.

### Feature-area coverage (designed)

See `docs/implementation/evidence/phase40-interactive-catalog-design-0623/design-complete-review.json` → `featureAreaCoverage`.

### Why 10000/platform is unmet

Current product surfaces cannot honestly yield 10000 mutually distinct full-chain scenarios without new Keys/flows. Intentionally **not** expanded: per-asset prefab megas (339), per-pack transfer clones (16), preset strength matrices. Missing surfaces listed in catalog `honesty.missingProductSurfaces`.

## Explicit statement

**Design of every honest distinct full-chain scenario grounded in current `studio_editor_ui` product surfaces is complete for this pass. Execution has NOT resumed.** Next step (owner-approved) is multi-platform implementation against the same `scenarioId`s — not further execution on an unfinished padded catalog.

## Artifacts

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json`
- Design script: `tools/3platform/complete_interactive_catalog_design_0623.py`
- Inventory: `tools/3platform/phase40-distinct-coverage-inventory.json` (`slice0623`)
- Evidence: `docs/implementation/evidence/phase40-interactive-catalog-design-0623/`

## Consequences

- Adapters may bind scenarioIds, but **executedFullChain stays frozen** until owner opens execution after accepting this design.
- densityBarMet remains false; formal gates unmarked.
