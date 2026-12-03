/// Shared validation, equal-power pan, and FFmpeg 7.1.5 unit notes
/// for Phase 17.01 stem mastering. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=...` on FFmpeg 7.1.5:
///   * `volume` accepts a dB suffix (`volume=-6.0dB`).
///   * `highpass` / `lowpass` take Hertz as `f` / `frequency`
///     (0..999999). This planner narrows that to 20..20000 Hz.
///   * `pan` takes `stereo|c0=gL*c0|c1=gR*c1` for a constant-power
///     stereo balance. Coefficients use
///     `gL = √2 · cos((pan + 1) · π / 4)` and
///     `gR = √2 · sin((pan + 1) · π / 4)`, so centre is unity on both
///     sides.
///   * `amix` uses `inputs=N:duration=longest:normalize=0` so input
///     gains are not renormalized (the filter default `normalize=true`
///     would divide by the number of inputs).
///   * `alimiter` `limit` is linear amplitude (0.0625..1), i.e.
///     `10^(dB/20)`. `level=false` disables auto makeup so the
///     ceiling is not re-boosted; `latency=true` compensates the
///     lookahead delay so output duration matches the input.
library;

import 'dart:math' as math;

import '../dsp_math.dart';
import '../fx_chain/fx_units.dart';

export '../fx_chain/fx_units.dart';

/// Treat pan values this close to zero as centre (skip the pan filter).
const stemPanEpsilon = 1e-12;

/// Treat gain values this close to zero as unity (skip `volume`).
const stemGainEpsilonDb = 1e-12;

/// Per-stem / master gain floor, in dB.
const stemGainDbMin = -60.0;

/// Per-stem / master gain ceiling, in dB.
const stemGainDbMax = 24.0;

/// Combined template gain plus per-track offset floor, in dB.
const stemEffectiveGainDbMin = -84.0;

/// Combined template gain plus per-track offset ceiling, in dB.
const stemEffectiveGainDbMax = 48.0;

/// Per-track gain offset floor, in dB.
const stemGainOffsetDbMin = -24.0;

/// Per-track gain offset ceiling, in dB.
const stemGainOffsetDbMax = 24.0;

/// High-pass / low-pass cutoff floor, in Hz.
const stemFilterHzMin = 20.0;

/// High-pass / low-pass cutoff ceiling, in Hz.
const stemFilterHzMax = 20000.0;

/// Master true-peak ceiling floor (FFmpeg `alimiter` `limit` = 0.0625).
const stemMasterCeilingDbTpMin = -24.0;

/// Master true-peak ceiling cap (FFmpeg `alimiter` `limit` = 1.0).
const stemMasterCeilingDbTpMax = 0.0;

/// Accepted range for nominal peak / RMS observations, in dBFS.
const stemNominalLevelDbMin = -120.0;

/// Accepted range for nominal peak / RMS observations, in dBFS.
const stemNominalLevelDbMax = 12.0;

/// Maximum accepted FFmpeg input index (aligned with `amix` input cap).
const stemInputIndexMax = 32766;

/// Left / right linear gains for an equal-power pan in `[-1, +1]`.
(double, double) equalPowerStemPanGains(double pan) {
  requireInRange(pan, 'pan', -1.0, 1.0);
  final angle = (pan + 1) * math.pi / 4;
  final scale = math.sqrt(2);
  return (scale * math.cos(angle), scale * math.sin(angle));
}

/// Constant-power stereo balance fragment, or `null` when [pan] is centre.
String? compileStemPanFilter(double pan) {
  requireInRange(pan, 'pan', -1.0, 1.0);
  if (pan.abs() < stemPanEpsilon) return null;
  final (gainL, gainR) = equalPowerStemPanGains(pan);
  return 'pan=stereo|'
      'c0=${formatFilterNumber(gainL)}*c0|'
      'c1=${formatFilterNumber(gainR)}*c1';
}

/// Linear `alimiter` `limit` for a validated true-peak ceiling in dBTP.
double limiterLinearFromCeilingDbTp(double ceilingDbTp) {
  requireInRange(
    ceilingDbTp,
    'masterTruePeakCeilingDbTp',
    stemMasterCeilingDbTpMin,
    stemMasterCeilingDbTpMax,
  );
  return clampDouble(
    dbToLinearAmplitude(ceilingDbTp, 'masterTruePeakCeilingDbTp'),
    ffmpegLimiterLimitLinearMin,
    ffmpegLimiterLimitLinearMax,
  );
}

/// FFmpeg 7.1.5 `alimiter` fragment that holds [ceilingDbTp] without makeup.
String compileMasterLimiterFragment(double ceilingDbTp) {
  return 'alimiter='
      'limit=${formatFilterNumber(limiterLinearFromCeilingDbTp(ceilingDbTp))}:'
      'level=false:'
      'latency=true';
}

/// FFmpeg `volume=` fragment, or `null` when [gainDb] is effectively 0.
String? compileVolumeDbFragment(double gainDb, String name) {
  requireFinite(gainDb, name);
  if (gainDb.abs() < stemGainEpsilonDb) return null;
  return 'volume=${formatFilterNumber(gainDb)}dB';
}

/// Round [value] to the same decimal text used by canonical JSON so
/// in-memory equality survives a `toJson` / `fromJson` round-trip.
double canonicalizeStemDouble(double value, String name) {
  requireFinite(value, name);
  return double.parse(formatFilterNumber(value));
}

int requireJsonIntArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
}

Map<String, Object?> asObjectMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
