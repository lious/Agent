# ADR 0448 — Adobe `.cube` 3D LUT parser and Rec.709 video scope analyzer

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 16.02 / @美术设计

## Context

Phase 16 needed a Web-safe color-science engine for Adobe `.cube` 3D
LUT parse / serialize / trilinear sample, plus professional Rec.709
video scopes (luma waveform, RGB parade, Cb/Cr vectorscope) and a
broadcast legal / gamut audit. The work must not import `dart:io`
into `packages/studio_color_hdr`, must not use Dart2JS-unsafe
int64-max sentinels, must not ship or copy a commercial LUT file,
and must not claim a GPU scope renderer or default-workbench chrome
(reserved for Increment 16.05). Existing `src/video_scopes.dart`
symbols stay untouched.

## Decision

1. **`CubeLut3D`** parses a standard Adobe `.cube` 3D LUT: `TITLE`
   (quoted or unquoted), `LUT_3D_SIZE` in `2..=65`, optional
   `DOMAIN_MIN` / `DOMAIN_MAX`, comments, blank lines, and LF / CRLF.
   `LUT_1D_SIZE`, a missing size, a wrong lattice count, non-finite
   values, or an inverted domain throw `CUBE_LUT_INVALID`.
   `sample(r, g, b, {strength})` normalizes the input by the domain,
   clamps it, and trilinear-interpolates the RGB lattice; `strength`
   blends the input with the LUT result (`1` is full LUT).
   `identity` is exact on and off lattice points.
   `teal_orange_cinematic` and `warm_vintage_fade` are original
   parametric looks (not scans or copies of commercial LUTs).
   `toCubeString` and lexicographic JSON round-trip.

2. **`ScopeRgbBuffer`** accepts normalized or 8-bit RGB frames.
   **`VideoScopeAnalyzer`** emits a `VideoScopeReport` with Rec.709
   luma waveform, RGB parade, and a Cb/Cr vectorscope that records
   max chroma radius and proximity to the conventional 123° I-line
   / skin-tone reference (default ±10° band, near-neutral greys
   excluded). Broadcast legal / gamut audit uses studio range
   `16/255`–`235/255` by default and reports super-black /
   super-white / out-of-gamut ratios with bilingual
   (`BROADCAST_SUPER_BLACK` / `BROADCAST_SUPER_WHITE` /
   `BROADCAST_OUT_OF_GAMUT`) diagnostics. Config, buffer, and report
   documents have lexicographic JSON key order and a stable
   round-trip.

## Consequences

- `packages/studio_color_hdr/lib/` stays zero `dart:io`. New scope
  sources contain no `0x7fff…` or `1 << 63` literals. The only
  `studio_color_hdr.dart` change is one appended
  `export 'src/scopes/scopes.dart';`.
- This is a CPU data engine. It does not render a scope UI, apply a
  LUT inside FFmpeg, or wire chrome into the default workbench
  (reserved for Increment 16.05).
- Independent verification after isolated replay of
  `/workspace/studio-p16-lut-and-scopes` @
  `e6a474c90b2908ae521e7e72efc5156cef62db88` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **133/133** (existing 109 +
    24 new `lut_and_video_scopes_test.dart` cases)
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_color_hdr/lib/src/scopes/`
