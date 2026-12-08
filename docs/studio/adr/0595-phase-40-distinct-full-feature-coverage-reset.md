# ADR 0595 — Distinct full-feature coverage reset (t421u + t422u)

- **Status**: Accepted (honesty reset + counting rules + first distinct slice)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Owner corrections**: t421u (mutually distinct / full-feature; no param mega counting); t422u (**per-platform** ≥5000, not cross-platform sum)
- **Baseline tip**: `17f7616ab75d637c148a664260b58cc362e04586` (ADR 0593). Tip may advance with ADR 0594 Web real-encode; do not fight those files.

## Decision

1. **Revoke** ADR 0587 / inventory v1 claim that `currentCasesAfter0587Approx: 5697` met the density floor. Under t421u that number is **invalid** — it counted parameterized mega/dense loops (frames, ids, enum grids) as separate cases.
2. Set **`densityBarMet=false`** everywhere that previously said MET under 0582–0587.
3. Adopt inventory schema **`studio.phase40.distinctCoverage.v2`** in
   `tools/3platform/phase40-distinct-coverage-inventory.json`.
4. **Per-platform floor (t422u)**: each platform needs its **own** ≥5000 distinct-behavior count. Linux is the primary cloud target first; then Web; then Android. Summing Linux+Web+Android (or host-label-only duplicates) does **not** satisfy any single platform.
5. Keep old mega/dense files for regression value; **stop counting them** as distinct coverage except where a documented rule shows each iteration hits a **qualitatively different** branch (then count those branches, not the loop cardinality).
6. Land a **modest first distinct slice** for uncovered refuse/state-machine paths (quality over rushing to 5000 in one ADR).
7. Do **not** mark formal launch acceptances (I-010 / I-023 / 真机 / store / paid / XD / OS cold / Web 60s).

## Counting rules (normative)

Counts are **unique behavior IDs / scenarios** with different ops, media roles, UI paths, refuse reasons, or state machines.

| Counts | Does NOT count |
| --- | --- |
| One row per unique user-visible or API behavior path | `for (frames in …) test(...)` grids |
| Distinct refuse reasons / state branches | Same op with only numeric/id parameter changes |
| Different media roles when the rule branch differs | Host-label-only copies across platforms (no multiply for one platform) |
| Parameterized file → **1** (or few) unless each iteration is a **qualitatively different** rule branch (must document) | Mega/dense residual grab-bags toward the floor |

**Platforms**: `linux`, `web`, `android` (later ios/windows/macos). Floor **5000 per platform**. Cross-platform shared tests may be reused, but each platform’s inventory is scored separately; a Linux-only session test does not fill Web’s floor.

## Revoked numbers

| Claim | Status |
| --- | --- |
| inventory `5697 ≥ 5000` (ADR 0587) | **REVOKED** under t421u |
| `densityBarMet=true` / “bar met” from 0585–0587 | **REVOKED** |
| Summing multi-platform cases toward one 5000 | **FORBIDDEN** (t422u) |
| `gates.densityBar: MET` in commercial report | Must read **NOT MET** |

Legacy mega files remain on disk; their pass counts are regression signal only.

## Coverage map summary

See `phase40-distinct-coverage-inventory.json` for the behavior matrix. Honest estimate of **designed** distinct behaviors exercisable today (all surfaces, once each) is on the order of **hundreds**, not thousands — **far below 5000 per platform**. Closing the gap requires new distinct product paths / scenarios, not more slip-frame variants.

## First distinct slice (this ADR)

`commercial_distinct_refuse_state_paths_test.dart` — mutually distinct refuse / chrome state paths (slide multi-select, left/right insufficient, slip empty selection, locked delete message, escape cheatsheet/settings, additive select, invalid addTrack/rate/pose, editClip overlap/locked). No mega grab-bag.

## Consequences

Density campaign restarts under honest distinct + per-platform rules. Formal acceptances remain unmarked. Web encode 0594 work stays orthogonal.
