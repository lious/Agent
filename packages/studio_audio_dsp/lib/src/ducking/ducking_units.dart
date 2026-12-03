/// Shared validation and FFmpeg 7.1.5 unit notes for Phase 15.01
/// auto-ducking. Web-safe: no dart:io.
///
/// FFmpeg 7.1.5 `sidechaincompress` units, verified with
/// `ffmpeg -hide_banner -h filter=sidechaincompress`:
///   * `threshold` is linear amplitude (0.000976563..1), not dB.
///     Default 0.125 is about -18 dBFS.
///   * `ratio` is a unitless ratio (1..20).
///   * `attack` and `release` are milliseconds (0.01..2000 and
///     0.01..9000). There is no `hold` parameter; hold lives only in
///     the planned envelope / `volume` automation graph.
///   * `makeup` is a linear gain (1..64). Downward ducking leaves
///     makeup at 1 (0 dB) so unducked music is not boosted.
///   * `knee` is a linear ratio (1..8); default 2.82843 is 9 dB.
///     Dart-facing [kneeDb] is converted with 10^(dB/20).
///   * `detection` is `peak` or `rms` (default `rms`).
///   * `link` is `average` or `maximum` (default `average`).
///   * `level_in` / `level_sc` are linear gains (0.015625..64).
///
/// `highpass` takes Hertz as `f` / `frequency`. `volume` expressions
/// are linear amplitude multipliers and must use `eval=frame` for
/// time-varying envelopes. Input pad convention: `0:a` is the music
/// bed, `1:a` is the speech sidechain.
library;

import '../fx_chain/fx_units.dart';

export '../fx_chain/fx_units.dart';

/// Time comparison / zero-length envelope epsilon, in seconds.
const duckingTimeEpsilonSec = 1e-9;

/// Gain comparison epsilon, in decibels.
const duckingGainEpsilonDb = 1e-6;

/// Maximum accepted music-bed duration (24 hours), in seconds.
const duckingMusicDurationSecMax = 86400.0;

/// Convert milliseconds to seconds after a finite check.
double msToSec(double ms, String name) {
  requireFinite(ms, name);
  return ms / 1000.0;
}
