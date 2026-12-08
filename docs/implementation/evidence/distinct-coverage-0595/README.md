# ADR 0595 — Distinct full-feature coverage reset (evidence)

- **Timezone**: Asia/Shanghai
- **Corrections**: t421u (mutually distinct; no param mega counting); t422u (per-platform ≥5000)

## Revoked

| Claim | Value | Status |
| --- | --- | --- |
| inventory after 0587 | 5697 | **REVOKED** under t421u |
| densityBarMet (0587) | true/MET | **REVOKED** |
| Cross-platform sum toward one 5000 | — | **FORBIDDEN** (t422u) |

## Inventory

- `tools/3platform/phase40-distinct-coverage-inventory.json` (v2)
- Floors: linux=5000, web=5000, android=5000 (independent)
- Approx at ADR land: linux coveredDistinct≈241 gap≈4759; web≈6; android≈0

## First distinct slice

- File: `packages/studio_editor_ui/test/commercial/commercial_distinct_refuse_state_paths_test.dart`
- Result: **14/14** passed (Linux cloud)
- No mega grab-bag; each test is a different refuse/state path

## Formal acceptances

All remain unmarked / false.
