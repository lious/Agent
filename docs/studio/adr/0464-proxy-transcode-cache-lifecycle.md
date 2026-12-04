# ADR 0464 — Proxy transcode policy, planner, and cache lifecycle manager

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 19.03

## Context

Phase 19 targets multicam alignment, highlight editing, and delivery
budgets. Editors also need a deterministic, Web-safe planner that can
decide when a high-resolution or high-bitrate source should get a
lightweight proxy, reuse or rebuild an existing artifact, and then
reclaim cache under a quota without evicting pinned or in-use work.
The work belongs in `packages/studio_document`, must not import
`dart:io` or use dart2js-unsupported 64-bit integer literals, must not
claim a reserved ADR number in the originating clone, and must not
wire the default workbench (reserved for a later assembly increment).

## Decision

1. **`ProxyTranscodePolicy`** exposes three built-in proxy tiers via
   `builtInPresets` / `builtInById`:

   - `half_res_h264_fast` — scale 0.5, cap 1920×1080 60 fps,
     H.264 High / yuv420p in MP4 (~8 Mbps video)
   - `quarter_res_mobile_edit` — scale 0.25, cap 1280×720 30 fps,
     H.264 Baseline in MP4 (~2.5 Mbps; typical 4K sources land at
     540p)
   - `prores_proxy_1080p` — intra-frame ProRes 422 Proxy (`apco`)
     in MOV, capped at 1080p, never upscales, frame rate is
     preserved (never raised)

   Default trigger thresholds fire on 4K width or pixel count, a
   high source bitrate, 10-bit (or deeper) media, high frame rates
   above 60 fps, or HEVC / AV1 / RAW codecs. Target dimensions are
   even-aligned and never exceed the source. Volume estimates use
   bitrate × duration plus audio and container overhead, saturating
   at the JS-safe integer maximum `(1 << 53) - 1`.

2. **`ProxyTranscodePlanner`** classifies each source as
   `skipNotNeeded`, `reuseValid`, `generateNew`, or `rebuildStale`.
   It emits a stably sorted transcode queue (priority, then pixels,
   then `assetId`) and a summary of projected disk increment,
   reclaim, and net delta. Duplicate source ids and invalid content
   hashes are rejected.

3. **`CacheLifecycleManager`** manages four cache categories
   (`proxy`, `renderPreview`, `waveformThumbnail`, `orphan`) and
   produces a dry-run `CacheEvictionPlan`. Protected entries
   (pinned, current/open project, locked assets, or a
   policy-protected category) are never evicted. Remaining entries
   are evicted in a fixed order: non-protected orphans first (when
   enabled), then TTL expiry against an explicit `nowEpochMs`, then
   LRU quota by `lastAccessed` then `entryId`. Category stats and
   decision lists are deterministically ordered.

   All models and plans support key-sorted canonical JSON
   round-trips and a stable `canonicalHash` (`sha256:…`). This is a
   planner; it does not spawn FFmpeg or write cache files.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`. New
  `lib/src/proxy_cache/` sources and `test/proxy_cache_test.dart`
  contain no `0x7fff…` or `1 << 63` literals (the latter appears
  only in a comment that forbids it). The only
  `studio_document.dart` change is one appended
  `export 'src/proxy_cache/proxy_cache.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p19-proxy-cache` @
  `a01250f824d3eafd1c21e68b84d6d30843e26d69` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **803/803** (existing
    776 + 27 new `proxy_cache_test.dart` cases)
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_document/lib/src/proxy_cache/` and
    `packages/studio_document/test/proxy_cache_test.dart`
  - The source clone was left untouched.
