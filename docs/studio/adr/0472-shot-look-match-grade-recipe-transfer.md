# ADR 0472 — Shot look-match grade recipe transfer planner

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 21.04

## Context

Phase 21 covers program loudness compliance, dialogue-driven B-roll
placement, client review notes, and shot-level grade transfer.
Increment 17.02 / ADR 0453 already ships a batch exposure and white-
balance sync planner under `lib/src/batch_match/**`. Editors still
need a complementary, Web-safe planner that can migrate a hero-shot
*full* grade recipe — exposure, white balance, contrast, saturation,
highlights / shadows, lift-gamma-gain color balance, and an optional
LUT — onto other shots, with strength control, per-step clamps, and
skin-tone protection, without mutating the 17.02 sources. The work
belongs in `packages/studio_color_hdr`, must stay Web-safe (no
`dart:io`, no dart2js-unsupported 64-bit integer literals), must not
claim a reserved ADR number in the originating clone, and must not
wire the default workbench (reserved for a later assembly increment).

## Decision

1. **`GradeRecipe` / `ColorBalanceTriple`** is a serializable
   per-shot grade: exposure compensation (EV), correlated color
   temperature / tint, contrast, saturation, highlight / shadow
   offsets, three-way color balance (lift / gamma / gain; neutral
   is lift = 0, gamma = 1, gain = 1), and an optional LUT
   identifier plus mix. `GradeRecipe.identity` is the uncorrected
   recipe with a D65 6504 K white point (the same reference used
   by Increment 17.02). `lutId == null` requires `lutMix == 0`.
   Canonical JSON folds `-0.0` and rejects `NaN` / `Infinity`.

2. **`LookMatchPlanner`** takes a reference `GradeRecipe` and each
   target shot's current statistics / existing recipe, then
   linearly interpolates a destination recipe at a configurable
   transfer strength in `[0, 1]`. Built-in safeguards include a
   maximum single-step transfer clamp, a high skin-tone-ratio
   protection that attenuates saturation and white-balance
   migration, and LUT mixing that never introduces the reference
   LUT at strength `0`. `LookMatchShotStats.fromExposureWhiteBalanceStats`
   is a read-only adapter over the 17.02 statistics types;
   `lib/src/batch_match/**` is not modified.

3. **`LookMatchPlan`** is sorted by `shotId` lexicographically, so
   shuffled inputs produce a byte-identical plan, JSON, and
   Markdown recipe comparison table. The plan aggregates
   confidence, warnings, clamps, and per-parameter deltas. This
   is a planner; it does not render pixels, apply a LUT file, or
   spawn FFmpeg.

## Consequences

- `packages/studio_color_hdr/lib/` stays zero `dart:io` on the new
  `lib/src/look_match/` sources and `test/look_match_test.dart`.
  Those paths contain no `0x7fff…` or `1 << 63` literals. The only
  `studio_color_hdr.dart` change is one appended
  `export 'src/look_match/look_match.dart';`. Existing
  `lib/src/batch_match/**` sources are unchanged.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p21-look-match` @
  `4eeb5995597cd988b4a942386276ebb6d46fb546` into
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **178/178**
    (including **22/22** in `look_match_test.dart`)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. The source clone was not modified (HEAD remained
  `4eeb5995597cd988b4a942386276ebb6d46fb546`, working tree clean).
