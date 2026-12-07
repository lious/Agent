/// Deterministic keep-size edge-preserving soft blur planner.
///
/// Compiles frame size, frame rate, source duration and a
/// caller-declared `luma_radius` / `lr` (closed interval [0.1, 5]) /
/// `luma_strength` / `ls` (closed interval [-1, 1]) pair, plus optional
/// chroma / threshold options, into a reproducible FFmpeg `smartblur`
/// graph. Locked option order follows this host's AVOptions short
/// names: `lr`, `ls`, `lt`, `cr`, `cs`, `ct`. Applied graphs always
/// write all six keys, then append `format=yuv420p` like the sibling
/// `dblur` / `shear` modules. The documented export graphs are
/// `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`
/// and
/// `[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]`.
/// A bare `smartblur` and `enable=` are never emitted.
///
/// The planner never invents automatic radius or strength detection,
/// never launches FFmpeg, and never substitutes `gblur`, `dblur`,
/// `boxblur`, `hqdn3d` or `avgblur` for keep-edge soft blur. A missing
/// strength declaration, or `ls=0`, emits an empty graph with
/// `insufficientSmartblurSpec`. Out-of-range radius or strength emit
/// an empty graph with `invalidSmartblurSpec` and are not clamped.
/// Non-finite numbers are rejected with [ArgumentError] at
/// construction and JSON. A bare `smartblur` on this host is
/// bit-identical to writing all default keys
/// `lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31` and **is not** identity, so
/// it is never used as `report_only`. `ls=0` **is** identity and is
/// never claimed as an applied blur. `report_only` is an empty graph
/// and echoes the declared `lr` / `ls` / `lt` / `cr` / `cs` / `ct`
/// and frame size. Web-safe: no `dart:io`.
library;

export 'smartblur_enums.dart';
export 'smartblur_exceptions.dart';
export 'smartblur_plan.dart';
export 'smartblur_planner.dart';
export 'smartblur_preset.dart';
export 'smartblur_request.dart';
