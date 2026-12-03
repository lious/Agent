# ADR 0409 — High-resolution media proxy & smart timeline prerender

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 9.00 / user-directed

## Context

4K/8K masters make timeline scrubbing and filter preview expensive. The existing
`ProxyMediaManager` / `ProxyMode` half|quarter path needed a graded high-res
policy, an edit-vs-export path split, and a fingerprint-aware timeline
pre-render cache that only rebuilds dirty intervals.

## Decision

1. **`HighResProxyPolicy` (pure Dart)** grades UHD/high-fps/high-bitrate media
   into `half` / `quarter` / `lightweight540p` with even-aligned geometry,
   bitrate targets, and a stable SHA-256 cache key.
2. **`ProxyPlaybackSwitchController`** prefers a ready proxy for edit playback
   and honestly falls back to the master when the proxy is missing.
   `resolvePathForExport` always returns the high-res master.
3. **`FfmpegProxyTranscoder` (desktop IO)** runs real FFmpeg with
   `-progress pipe:1`, `-movflags +faststart`, atomic `.stage.` rename, cache
   hit skip, and cancel cleanup. Web uses `UnavailableProxyTranscoder`.
4. **`TimelinePreRenderPlanner` (pure Dart)** tracks
   `valid|stale|rendering|failed` segments keyed by canonical content
   SHA-256 fingerprints, prioritizes dirty work near the playhead, and LRU-
   evicts under a disk budget.
5. **`FfmpegPreRenderExecutor` (desktop IO)** materializes dirty intervals as
   low-latency intermediates; Web uses `UnavailablePreRenderExecutor`.
6. Default workbench exposes a **prefer-proxy preview** switch and a **smart
   prerender status bar** (green cached / red dirty counts + one-click dirty
   prerender). Demo wires real FFmpeg ports; Web wires honest unavailable
   stubs.

## Consequences

- Default `studio_media_cache` export stays Web-safe (zero `dart:io`).
- Export path cannot silently pick a proxy.
- Weights and generated media stay outside the repo (`/tmp`, `/workspace/models`).
- Does not modify `studio_nle_ops`, `studio_document`, `studio_interchange`,
  or `studio_model_runtime`.
