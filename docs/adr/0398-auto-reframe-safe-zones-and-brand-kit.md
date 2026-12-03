# ADR 0398 — Auto-Reframe / Safe Zones & Brand Kit Title Cards (6.03 + 6.05)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 6.03 + 6.05
- Source replay: `b0b460ef5559b5705dd5e82b6f547ee800b40c43` (`@美术设计` / `/workspace/studio-p6-reframe-brandkit`)

## Context

Phase 6 needs multi-platform reframe/safe-zone geometry and Brand Kit /
parametric title-card contracts before default workbench UI wiring. This slice
lands **core engines** only in `packages/studio_motion_fx` and
`packages/studio_prefab_assets` (Web-safe, zero `dart:io`).

## Decision

1. **6.03** `AutoReframePlanner` + `PlatformSafeZoneSpec`: rule-based 16:9 →
   9:16 / 1:1 / 4:5 crop keyframes (optional `MotionTrackPath` smoothing,
   edge clamp, center fallback). Metadata sets
   `performsModelInference: false` — **does not claim general AI subject
   detection**. Four-platform UI occlusion safe zones (YouTube Shorts / TikTok /
   Instagram Reels / X) with WCAG AA contrast metadata.
2. **6.05** `BrandKit` + `studio.titleCard.v1` + `BrandKitApplier`: palette,
   `FontPolicy`, logo watermark slots, intro/outro slots, retained `CC0-1.0`
   licensing fields (no license washing). Missing/empty font policy hard-fails
   with `BRAND_KIT_FONT_POLICY_MISSING`. Title-card templates are MOGRT-*style*
   JSON with `adobeMogrtBinaryCompatible: false` — **not Adobe binary MOGRT
   compatible**. Cross-project apply is a pure function with structured
   before/after diff and rollback check.
3. Isolate-replay onto `feat/studio-foundation-20261125` without modifying the
   teammate source clone; leave `assets/prefab/manifest.json` untouched.

## Consequences

- motion_fx suite 80/80; prefab_assets flutter tests 40/40.
- Default workbench UI integration remains a later Increment.
- Redlines and ledger counts stay untouched.

## Verification (parent, Asia/Shanghai)

`dart analyze packages/studio_motion_fx` 0; `flutter analyze` prefab/editor/
demo/web 0; `dart test packages/studio_motion_fx` 80/80; `flutter test`
packages/studio_prefab_assets 40/40; Python 46/46; Web/Linux debug builds exit
0; source clone HEAD unchanged; replayed files byte-identical.
