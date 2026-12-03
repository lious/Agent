# ADR 0417 — Social delivery matrix and export preflight

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 10.04 / @美术设计

## Context

Shipping the same master to YouTube, Shorts/Reels/TikTok, Feed and Bilibili
needs a conservative multi-aspect crop matrix plus export-time compliance
checks without claiming any network platform API upload.

## Decision

1. **`SocialDeliveryPreset`** catalogs seven conservative generic targets
   (YouTube 16:9, Shorts/TikTok/Reels 9:16, Feed 4:5 & 1:1, Bilibili 16:9
   60 fps) and reuses existing `PlatformSafeZoneSpec`.
2. **`BatchDeliveryMatrixPlanner`** derives multi-aspect crops (via
   `AutoReframePlanner`), loudness targets/`suggestedGainDb`, and
   deterministic cover-frame times from one `DeliveryMasterSpec`.
3. **`DeliveryPreflightChecker`** emits blocking/warning findings for offline
   media, safe-zone collisions, duration/loudness/true-peak/fps/resolution
   mismatches with bilingual fix hints and structured `details`.
4. All of the above stays Web-safe (zero `dart:io` in
   `packages/studio_motion_fx/lib/`).

## Consequences

- Export UI can preview a multi-platform matrix before encoding.
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
