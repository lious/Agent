# ADR 0619 — Grow interactive scenario catalog + six-platform adapter skeleton (t429u / t430u)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `68ff8bb9` (ADR 0618)
- **Owner bars**: t421u–t428u + **t429u** + **t430u**
- **Counting**: v5 + full-chain + **t430u per-platform asserts**
- **densityBarMet**: **false**
- **Formal gates**: unmarked

## Decision

### Catalog growth (t429u)

Grow `tools/3platform/phase40-interactive-scenario-catalog.json` from real product surfaces:

- Uncovered actionable `studio_editor_ui` Keys (p6–p11, p30–p36 presets/plans, clipboard/marker/caption/compliance/cloud/ai/hub/resource/prerender, …)
- Concrete expansions of template Keys (locales, compliance regions, subscription SKUs, caption formats)
- `EditingBayPanelId` opens, hub tools/scenes, prefab manifest apply/card + look chip/role/expression/outfit + subcategory/category lanes
- Model-pack install-start per official pinned pack; workbench workspace presets

**Unique designed scenarioIds: 1687** (was 986; **+701**). No param-mega / title-only fluff.

### Hard ceiling (honest)

Cannot invent rows to hit 10000/platform. Remaining gap needs new product surfaces (more official presets, mobile-only Keys, delivery/export matrices, per-clip inspector Keys, more packs/drafts). See catalog `honesty.productGapsToDesignMore`.

### t430u — six platforms + platform-specific UI/response

Full platform set is **exactly**:

`ios` · `android` · `windows` · `linux` · `macos` · `web`

- Floor **≥10000 executed full-chain** is **per each** of these six (not a subset, not a sum).
- Schema **v1.1**: `shared.{data,logic,uiDisplay,interactionResponse}` + `platforms.<os>.{applies, uiDisplay, interactionResponse, optional data/logic}`.
- UX presentation differences (mobile sheet/bottom-nav, web download/banner, desktop tabs) live in **per-platform overrides**, not ×6 scenarioId copies.
- Mint a new `scenarioId` only when the **product contract** (data/logic outcome) differs.

Designed-per-platform (appliesTo):

| Platform | Designed | Gap to design |
| --- | ---: | ---: |
| linux | 1687 | 8313 |
| windows | 1684 | 8316 |
| macos | 1684 | 8316 |
| web | 693 | 9307 |
| android | 179 | 9821 |
| ios | 179 | 9821 |

### Adapter skeleton (all six)

| Platform | Status | Path |
| --- | --- | --- |
| linux | reference harness + pilot | `catalog_scenario_linux_harness.dart` / `catalog_scenario_pilot_0619_linux_test.dart` |
| web | stub | `tools/3platform/adapters/web_catalog_runner_stub.md` |
| android | stub | `tools/3platform/adapters/android_catalog_runner_stub.md` |
| ios | stub | `tools/3platform/adapters/ios_catalog_runner_stub.md` |
| windows | stub | `tools/3platform/adapters/windows_catalog_runner_stub.md` |
| macos | stub | `tools/3platform/adapters/macos_catalog_runner_stub.md` |

Matrix: `tools/3platform/adapters/README.md`.

### Linux pilot (t425u execute)

**23/23** catalog scenarioIds executed full-chain green via `flutter test` (drawers, settings opens, scrub fractions, media insert, locale en/ar, compliance us, editing-bay model packs, hub tool captions).  
`coveredInteractiveUi`: linux=**23**; other platforms=**0**.  
Legacy 0611–0617 remains demoted until rewritten to scenarioIds.

### Forbidden

- SoftInteract / Key-tap as interactive floor
- ×6 fluff scenarioIds for chrome-only diffs
- Claiming density bar / formal gates / 真机 / store / paid / I-010 / I-023
- Divergent per-platform scenario lists that abandon shared scenarioIds

## Consequences

- Next: implement more catalog scenarioIds on Linux reference adapter; bind Web/Android/iOS/Windows/macOS stubs to the same IDs with platform asserts.
- Inventory reports unique designed, designedPerPlatform, executedFullChainPerPlatform separately.
