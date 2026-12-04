/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 21.01
/// programme loudness conformity planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=...` on FFmpeg 7.1.5:
///   * `loudnorm` `I` / `i` is the integrated-loudness target in LUFS
///     (range -70..-5, default -24). It is not a linear amplitude.
///   * `loudnorm` `LRA` / `lra` is the loudness-range target in LU
///     (range 1..50, default 7).
///   * `loudnorm` `TP` / `tp` is the maximum true peak in dBTP
///     (range -9..0, default -2). It is not a linear amplitude.
///   * `measured_I` is the measured integrated loudness in LUFS
///     (-99..0). `measured_LRA` is the measured LRA in LU (0..99).
///     `measured_TP` is the measured true peak in dBTP (-99..99).
///     `measured_thresh` is the measured relative-gate threshold in
///     LUFS (-99..0). `offset` is an additional gain in dB (-99..99).
///   * `linear=true` asks FFmpeg to apply a linear gain when the
///     measured LRA fits the target LRA. A two-pass invocation with
///     measured_* filled in is required for that linear path; a
///     one-pass `loudnorm` without measured_* is dynamic.
///   * `print_format=json` prints a JSON object (input_i, input_tp,
///     input_lra, input_thresh, target_offset, ...) on stderr after
///     a measurement or normalisation pass.
///   * `ebur128` reports `integrated` in LUFS, `range` in LU, and
///     (with `peak=true`) `true_peak` in dBFS, which is the true-peak
///     figure in dBTP. `astats` `Peak_level` is a sample peak in
///     dBFS, not a true-peak reading.
library;

import '../dsp_math.dart';
import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for tolerance / limiter decisions, in LU / dB.
const loudnessConformEpsilonDb = 1e-6;

/// BS.1770 relative-gate offset used when no measured threshold is
/// supplied, in LU. The gate is placed 10 LU below integrated loudness.
const loudnessConformDefaultThreshOffsetLu = 10.0;

/// Gain at or below this value emits [LoudnessConformWarning.largeAttenuation],
/// in dB (negative).
const loudnessConformLargeAttenuationDb = -12.0;

/// Gain at or above this value emits [LoudnessConformWarning.largeBoost],
/// in dB.
const loudnessConformLargeBoostDb = 8.0;

/// Accepted measured / diagnostic loudness floor, in LUFS / dBTP / LU.
const loudnessConformMetricMin = -120.0;

/// Accepted measured / diagnostic loudness ceiling, in LUFS / dBTP.
const loudnessConformMetricMax = 12.0;

/// Accepted measured LRA floor, in LU.
const loudnessConformLraMin = 0.0;

/// Accepted measured LRA ceiling, in LU (FFmpeg `measured_LRA` max is 99).
const loudnessConformLraMax = 99.0;

/// FFmpeg `loudnorm` `I` floor, in LUFS.
const loudnessConformTargetIMin = -70.0;

/// FFmpeg `loudnorm` `I` ceiling, in LUFS.
const loudnessConformTargetIMax = -5.0;

/// FFmpeg `loudnorm` `LRA` floor, in LU.
const loudnessConformTargetLraMin = 1.0;

/// FFmpeg `loudnorm` `LRA` ceiling, in LU.
const loudnessConformTargetLraMax = 50.0;

/// FFmpeg `loudnorm` `TP` floor, in dBTP.
const loudnessConformTargetTpMin = -9.0;

/// FFmpeg `loudnorm` `TP` ceiling, in dBTP.
const loudnessConformTargetTpMax = 0.0;

/// FFmpeg `measured_I` / `measured_thresh` floor, in LUFS.
const loudnessConformMeasuredIMin = -99.0;

/// FFmpeg `measured_I` / `measured_thresh` ceiling, in LUFS.
const loudnessConformMeasuredIMax = 0.0;

/// FFmpeg `measured_TP` floor, in dBTP.
const loudnessConformMeasuredTpMin = -99.0;

/// FFmpeg `measured_TP` ceiling, in dBTP.
const loudnessConformMeasuredTpMax = 99.0;

/// FFmpeg `offset` floor, in dB.
const loudnessConformOffsetMin = -99.0;

/// FFmpeg `offset` ceiling, in dB.
const loudnessConformOffsetMax = 99.0;

/// Integrated-loudness tolerance floor, in LU (half-width, >= 0).
const loudnessConformToleranceMin = 0.0;

/// Integrated-loudness / true-peak tolerance ceiling, in LU / dB.
const loudnessConformToleranceMax = 6.0;

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
}

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeConformDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Format a `loudnorm` target (`I` / `TP` / `LRA`) with one decimal.
String formatLoudnormTarget(double value) {
  requireFinite(value, 'loudnorm.target');
  final normalized = value.abs() < 1e-12 ? 0.0 : value;
  return normalized.toStringAsFixed(1);
}

/// Format a `loudnorm` measured_* / `offset` value with two decimals.
String formatLoudnormMeasured(double value) {
  requireFinite(value, 'loudnorm.measured');
  final normalized = value.abs() < 1e-12 ? 0.0 : value;
  return normalized.toStringAsFixed(2);
}

double clampMeasuredIntegratedLufs(double value) {
  return clampDouble(
    value,
    loudnessConformMeasuredIMin,
    loudnessConformMeasuredIMax,
  );
}

double clampMeasuredLra(double value) {
  return clampDouble(value, loudnessConformLraMin, loudnessConformLraMax);
}

double clampMeasuredTruePeak(double value) {
  return clampDouble(
    value,
    loudnessConformMeasuredTpMin,
    loudnessConformMeasuredTpMax,
  );
}

double clampMeasuredThresh(double value) {
  return clampDouble(
    value,
    loudnessConformMeasuredIMin,
    loudnessConformMeasuredIMax,
  );
}

double clampOffset(double value) {
  return clampDouble(value, loudnessConformOffsetMin, loudnessConformOffsetMax);
}

/// Default relative-gate threshold when the caller did not supply one.
double defaultMeasuredThreshLufs(double integratedLufs) {
  requireFinite(integratedLufs, 'integratedLufs');
  return clampMeasuredThresh(
    integratedLufs - loudnessConformDefaultThreshOffsetLu,
  );
}
