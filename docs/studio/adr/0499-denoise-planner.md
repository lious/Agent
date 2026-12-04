# ADR 0499 — Video denoise planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 26.03

## Context

Phase 26 is a capture-artifact repair and delivery-crop suite:
deinterlace, known-matte letterbox crop, video denoise, and
adeclip clipped-audio repair. Phase 25 explicitly deferred
`hqdn3d` / `nlmeans` denoise so that temporal `deflicker` would
not be confused with spatial / spatiotemporal noise reduction.
Editors need a Web-safe planner that, given frame geometry and
an optional noise-intensity hint, emits a deterministic FFmpeg
7.1.5 `hqdn3d` (primary) or `nlmeans` (heavier archival) graph
without substituting `deflicker`, broadcast legalize, LUT,
tone-map, `avgblur`, or `boxblur`. The work belongs in
`packages/studio_color_hdr/lib/src/denoise/`. `deflicker/`,
`broadcast_legalize/`, `scopes/`, `look_match/`, `batch_match/`,
`color_match/`, `color_lut.dart`, `tonemap.dart`, and `optical/`
were left untouched. Isolated replay kept dest barrel order
(ending in `deflicker` after 25.03) and only appended
`export 'src/denoise/denoise.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved
ADR number in the originating clone, and must not wire the
default workbench (reserved for 26.05).

## Decision

1. **`DenoisePlanner`** accepts a `DenoiseRequest` (width /
   height / frameRate / durationSeconds / presetId, optional
   `noiseIntensity` in `[0, 1]`) via `plan` / `planPreset` and
   compiles a `DenoisePlan` with filter kind, applied /
   report-only / pixels-unchanged flags, diagnostics, and a
   canonical hash. The planner does not spawn FFmpeg, does not
   read the clock, and does not use a RNG. Weak noise hints
   (`noiseIntensity ≤ 1/255`) omit the repair filter while
   keeping the plan OK. `report_only` never changes pixels.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5 help
   (`ffmpeg -h filter=hqdn3d` / `ffmpeg -h filter=nlmeans`):

   - `interview_light` — light spatial `hqdn3d`
     (`luma_spatial=6.0:chroma_spatial=4.5:luma_tmp=2.0:chroma_tmp=1.5`)
   - `run_and_gun` — stronger `hqdn3d` with temporal strength
     (`luma_spatial=10.0:chroma_spatial=8.0:luma_tmp=12.0:chroma_tmp=9.0`)
   - `archival_nlmeans` — heavier `nlmeans`
     (`s=6.0:p=7:pc=0:r=15:rc=0`)
   - `report_only` — empty filter graph; pixels unchanged

   Diagnostic codes include `DENOISE_INVALID`,
   `DENOISE_UNKNOWN_PRESET`, `DENOISE_NO_NOISE_HINT`,
   `DENOISE_NOISE_WEAK`, `DENOISE_NOISE_DETECTED`, and
   `DENOISE_REPORT_ONLY`. Canonical hashes are `sha256:` +
   normalized JSON.

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only `export 'src/denoise/denoise.dart';` after
   `deflicker`. This module only **plans video denoise**; it
   does not replace temporal deflicker, broadcast legalize,
   Look / LUT / tone-map, or optical film looks.

4. **`tools/local_render_ai/denoise_e2e.sh`** (mode `100755`)
   synthesizes a 160×90 / 24 fps / 48-frame additive-noise gray
   clip with a fixed red marker, plans the four presets plus a
   weak-noise `interview_light` case, composites with real
   FFmpeg 7.1.5, and checks noise-variance ratio, marker
   stability, and pixel SHA identity for `report_only` / weak
   paths. Temporary media lives under a `mktemp`
   `/tmp/studio_denoise_e2e.*` workdir and is removed on exit.

## Consequences

- New `lib/src/denoise/` sources and `test/denoise_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p26-denoise` @
  `3bc5101257cb66e20035b64f680cb160305f5f47` onto dest HEAD
  `7db1aec5bc6b4f20fd44fd62c9a3ae8adf6f41b2` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **229**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **253/253**
    (live dest baseline 229 + **24/24** in
    `denoise_test.dart`)
  - `bash tools/local_render_ai/denoise_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`).
    The official script was not modified. Source noise
    variance `0.003072085878`, source RGB SHA
    `81827823fb3a96adc51bb1380b522799b1966bcd47507569f815ae189448caa5`,
    marker `(20,20)–(36,36)` stable on every path:
    - `interview_light`
      (`hqdn3d=luma_spatial=6.0:chroma_spatial=4.5:luma_tmp=2.0:chroma_tmp=1.5`,
      plan hash
      `sha256:ab956472da51287c37d7bcd2a18c219c1949fc60ec920393cbc81d76a3e2b323`):
      variance ratio **0.95256857**, pixels changed
    - `run_and_gun`
      (`hqdn3d=luma_spatial=10.0:chroma_spatial=8.0:luma_tmp=12.0:chroma_tmp=9.0`,
      plan hash
      `sha256:e6eee2b182ad205ca67d219b367b15842ce283893adf1acda9c6961f4cb62567`):
      variance ratio **0.64829788**, pixels changed
    - `archival_nlmeans`
      (`nlmeans=s=6.0:p=7:pc=0:r=15:rc=0`, plan hash
      `sha256:6ee7c601888415cc897732100e923db64b8a73ed7f01ed962920b63e624cff68`):
      variance ratio **0.36368367**, pixels changed
    - `report_only`: empty graph; variance ratio 1.0; RGB SHA
      identical to source
    - weak `interview_light`: empty graph
      (`DENOISE_NOISE_WEAK`); RGB SHA identical to source
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no deflicker / legalize / LUT / avgblur / boxblur
  stand-ins, public 87-task counts stay 0/62/12/13 (XD
  0/8/1/1), LICENSE.core / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. Source clone left at
  `3bc5101257cb66e20035b64f680cb160305f5f47`, unmodified, push
  URL DISABLED.
