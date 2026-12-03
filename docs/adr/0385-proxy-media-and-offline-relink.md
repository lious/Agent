# ADR 0385 — Proxy media, offline Relink and media bin

Increment 5.02 · Phase 5A · 2026-12-03 (Asia/Shanghai)

## Decision

Extend studio_media_cache with pure Dart ProxyMediaManager, OfflineRelinkService
and MediaBinController. Original/half/quarter modes are separate from generation
states none/generating/ready/failed. Global preference and per-asset overrides
(including return to global) select playback references without changing the
original identity. Concurrent generation is coalesced by source hash/mode;
failed or missing delegates never return fake ready proxies.

FfmpegMediaProbe hashes and inspects a user-selected local URI using ffprobe;
FfmpegProxyGenerator verifies source hash, generates actual half/quarter even
video dimensions using external FFmpeg MPEG-4 + optional PCM audio, probes the
result and pins its content hash. The current development host FFmpeg is a GPL
build; no binary is downloaded/redistributed and no production LGPL qualification
is claimed. This is a desktop development delegate, not a shipping codec policy.

Media entries are immutable session state. Relink verifies content hash,
duration and media type, preserving asset identity, and records one undoable
session command. Filename/duration may suggest candidates in the pure service;
they never authorize a wrong-hash replacement. Media/proxy references and global
mode roundtrip JSON. Offline detection uses an injected exists delegate; the
panel runs it when mounted and offers explicit refresh. It is not a filesystem
watcher. A ready selected proxy can still be resolved when its original is offline.
Missing/changed proxy bytes fail at the content-verified cache adapter boundary.

## Product integration

The default workbench has a material-bin tab beside existing prefabs. It supports
video/audio/image/prefab type filters, online/offline/proxy states, keyword and tag
filters, desktop path-based import, proxy generation, per-asset selection, Relink
and timeline insertion. Hub and workbench have a global original / 1/2 / 1/4
selector and an explicit red OFFLINE/Relink banner. The hub material-bin action
creates a draft when necessary; no imported media is silently reset on insertion.
The offline banner opens the functional media/Relink panel. Source inventory is
mapped into 5.01 async extraction ports so imported video/audio can supply real
frames/peaks. Studio_demo injects probe, exists and proxy delegates.

The Web/core path has zero new dart:io imports and uses injectable safe ports.
Without a browser media-file/proxy backend, controls are disabled with an honest
unavailable message; this increment does not claim Web video decoding, Web proxy
encoding, OPFS durability or browser filesystem scanning. The desktop probe
currently admits timed video/audio; image/prefab records can be supplied through
the media-bin contract, but arbitrary image import is not claimed. The path
Relink dialog is not a native file-picker or recursive auto-discovery scanner.

## Limits and safety

Reuse original assets and source hash as truth; proxies are derived files. No
schema migration, original asset deletion, automatic source replacement, cloud
upload, paid API, third-party footage, or changes to frozen ledgers/tests. No
claim of native device qualification, long-form streaming waveform pyramid, LRU
cache eviction, or full production ProjectDocument command integration. These
remain separate plan gates; the session's current reversible JSON model is retained.

## Verification

Final five-target analyze: **0 issues**. Flutter suites: media cache **7/7**
(including actual FFmpeg half/quarter generation, dimensions, duration, failures,
real frame/PCM extraction and disk reads); focused editor **177/177** (including
Relink dialog, timeline insertion, exact undo/redo and media JSON recovery);
prefab **31/31**, desktop **41/41**, Web **16/16**. Total **272/272**.
Python guards: **43/43** (5.02 + 5.01 + planning + 4.91–4.99). Web debug build
at `/tmp/studio-web-build-5.02` and Linux debug build both **exit 0**.

Both frozen ledgers and studio_store.dart are byte-identical to the planning
baseline; SQLite remains v9, original counts 0/62/12/13 and XD 0/8/1/1.
LICENSE.core SHA-256 remains
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`.
The only dart:io import in the new cache package is its separate IO library;
Web imports none. Historical editor native barrel imports are unchanged and
are not advertised as Web-safe. Existing/frozen test files are unchanged.

Logs remain in `/workspace/pro-nle-5a-notes/502-*.log`. The tests generate
original local media; no user files or other assistants' source checkouts are
modified. These are development Linux and Flutter widget/build results, not
physical-device/browser-decode/production-license qualification.
