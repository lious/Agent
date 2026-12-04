/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 20.01
/// dialogue cleanup chain. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=...` on FFmpeg 7.1.5:
///   * `highpass` takes Hertz as `f` / `frequency` and `poles` 1 or 2
///     (default 2). Higher-order rumble rejection is done by cascading
///     identical `highpass` stages (2 × 2-pole = 4th-order).
///   * `afftdn` `nr` is a noise-reduction amount in dB (0.01..97).
///     `nf` is a noise-floor estimate in dB (-80..-20).
///   * `agate` `threshold` and `range` are linear amplitudes (0..1),
///     not dB. `range` is the closed-gate gain. Attack/release are ms.
///   * `equalizer` takes Hertz, Q (`width_type=q` / `t=q`) and dB gain.
///   * `deesser` uses 0..1 intensity (`i`), max de-essing (`m`), and
///     a 0..1 "frequency content to keep" (`f`) — `f` is not Hertz.
///     Precise sibilance cuts therefore also use `equalizer` at the
///     user-facing centre frequency.
///   * `acompressor` `threshold` is linear amplitude
///     (0.000976563..1), `makeup` is a linear gain (1..64), `knee`
///     is a linear ratio (1..8). Attack/release are milliseconds.
///   * `alimiter` `limit` is linear (0.0625..1), i.e. `10^(dB/20)`.
///     `level=false` disables auto makeup so the ceiling is not
///     re-boosted; `latency=true` compensates lookahead delay.
library;

import 'dart:math' as math;

import '../dsp_math.dart';
import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';

/// High-pass cutoff floor used by the dialogue cleanup chain, in Hz.
const dialogueHpfHzMin = 40.0;

/// High-pass cutoff ceiling used by the dialogue cleanup chain, in Hz.
const dialogueHpfHzMax = 200.0;

/// Adaptive high-pass cutoff cap, in Hz.
const dialogueHpfAdaptiveHzMax = 140.0;

/// FFmpeg `highpass` poles per stage (1 or 2).
const dialogueHpfPolesMin = 1;

/// FFmpeg `highpass` poles per stage (1 or 2).
const dialogueHpfPolesMax = 2;

/// Number of cascaded `highpass` stages (1 or 2).
const dialogueHpfCascadeMin = 1;

/// Number of cascaded `highpass` stages (1 or 2).
const dialogueHpfCascadeMax = 2;

/// FFmpeg `afftdn` `nr` floor, in dB. Zero means the stage is omitted.
const dialogueAfftdnReductionDbMin = 0.0;

/// FFmpeg `afftdn` `nr` ceiling, in dB. The filter allows up to 97;
/// this planner caps mild denoise well below that.
const dialogueAfftdnReductionDbMax = 24.0;

/// FFmpeg `afftdn` `nf` floor, in dB.
const dialogueAfftdnNoiseFloorDbMin = -80.0;

/// FFmpeg `afftdn` `nf` ceiling, in dB.
const dialogueAfftdnNoiseFloorDbMax = -20.0;

/// Parametric EQ frequency floor, in Hz.
const dialogueEqHzMin = 20.0;

/// Parametric EQ frequency ceiling, in Hz.
const dialogueEqHzMax = 20000.0;

/// Parametric EQ gain floor, in dB.
const dialogueEqGainDbMin = -18.0;

/// Parametric EQ gain ceiling, in dB.
const dialogueEqGainDbMax = 12.0;

/// Parametric EQ Q floor.
const dialogueEqQMin = 0.1;

/// Parametric EQ Q ceiling.
const dialogueEqQMax = 10.0;

/// Target integrated loudness floor, in LUFS.
const dialogueTargetLufsMin = -24.0;

/// Target integrated loudness ceiling, in LUFS.
const dialogueTargetLufsMax = -8.0;

/// Diagnostic loudness / level floor, in dB / LUFS / dBTP.
const dialogueDiagnosticDbMin = -120.0;

/// Diagnostic loudness / level ceiling (allows mild clipping).
const dialogueDiagnosticDbMax = 12.0;

/// Optional RT60 estimate floor, in seconds.
const dialogueRt60SecMin = 0.0;

/// Optional RT60 estimate ceiling, in seconds.
const dialogueRt60SecMax = 8.0;

/// Treat an EQ gain this close to zero as a skipped band.
const dialogueEqGainEpsilonDb = 1e-12;

int requireJsonIntArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
}

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeFxDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

void requireIntInRange(int value, String name, int min, int max) {
  if (value < min || value > max) {
    throw ArgumentError.value(value, name, 'must be in $min..$max');
  }
}

/// Butterworth high-pass attenuation in dB at [frequencyHz].
///
/// `|H| = 1 / sqrt(1 + (fc/f)^(2n))` where `n` is the total order
/// (`poles * cascadeCount`). The returned value is a non-negative
/// reduction amount (0 dB = no attenuation).
double butterworthHighpassReductionDb({
  required double frequencyHz,
  required double cutoffHz,
  required int order,
}) {
  requireFinite(frequencyHz, 'frequencyHz');
  requireFinite(cutoffHz, 'cutoffHz');
  if (frequencyHz <= 0 || cutoffHz <= 0 || order <= 0) {
    return 0.0;
  }
  final ratio = cutoffHz / frequencyHz;
  final power = math.pow(ratio, 2 * order).toDouble();
  if (!power.isFinite) {
    return 120.0;
  }
  final magnitude = 1.0 / math.sqrt(1.0 + power);
  if (!magnitude.isFinite || magnitude <= 0) {
    return 120.0;
  }
  return -linearToDb(magnitude);
}

/// Clamp a noise-floor estimate into the FFmpeg `afftdn` `nf` range.
double clampAfftdnNoiseFloorDb(double noiseFloorDb) {
  return clampDouble(
    noiseFloorDb,
    dialogueAfftdnNoiseFloorDbMin,
    dialogueAfftdnNoiseFloorDbMax,
  );
}
