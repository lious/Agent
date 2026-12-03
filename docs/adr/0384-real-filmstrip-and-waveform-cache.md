# ADR 0384 — Real filmstrip and waveform cache

Increment 5.01 · Phase 5A · 2026-12-03 (Asia/Shanghai)

## Decision and implementation

Introduce `studio_media_cache.dart`, a pure Dart library with content-pinned
MediaCacheSource, FilmstripCachePort/InMemoryFilmstripCache and
WaveformPeakCachePort/InMemoryWaveformPeakCache. Filmstrip keys contain asset,
source hash, duration, frame count and thumbnail width. PNG buffers are copied
at the memory cache boundary. `.wfpeak` is canonical version-1 UTF-8 data with
magic, sample rate, channels, bucket frame count, total frames and min/max/rms
arrays. Malformed/nonfinite data fails explicitly.

The separate `studio_media_cache_io.dart` calls an installed external FFmpeg,
verifies the input content hash, extracts actual PNGs / interleaved f32le PCM,
and writes derived PNG and `.wfpeak` files. Missing media/binary, extraction
failure, bad cache or changed source never produce synthetic frames/peaks.
PCM extraction currently admits sources up to 60 seconds; long-form streaming,
LRU and a multi-resolution waveform pyramid are not claimed in this increment.

ProTimelineEditor and DesktopWorkbenchShell accept async cache ports and source
bindings. Actual PNGs display “真实抽取帧”; no frames retain the non-decoded
reference-frame label. Missing PCM retains “未生成 PCM 波形”. Future identity
is pinned to source/cache request so a different source does not display stale
frames as real. The app composition accepts ports; studio_demo configures local
FFmpeg delegates. Source inventory/import UI is the next 5.02 integration step.
Web supports injected memory/browser adapters; no browser decoding is claimed.

## Tool licensing and execution boundary

The development host has external FFmpeg 7.1.5 built with --enable-gpl. It is
used only as an installed local developer tool; no binary is downloaded,
redistributed or labelled LGPL-qualified by this change. Shipping a vetted
FFmpeg build remains a separate license/capability gate. Tests use MPEG-4/PCM
and original lavfi video/sine fixtures, not third-party source footage.

## Validation

Five-target analyze: 0 issues. Flutter suites: media cache 3/3 (real FFmpeg
fixture and disk roundtrip included), focused editor 175/175, prefab 31/31,
desktop 41/41, Web 16/16; total 266/266. Python guards 40/40. Web debug build
at /tmp/studio-web-build-5.01 and Linux debug build both exit 0. Logs are retained
at /workspace/pro-nle-5a-notes/501-*.log. All results are development-host evidence,
not physical device, production-license or full browser decoding qualification. No frozen
acceptance, existing test, official ledger, LICENSE.core or SQLite schema change.
