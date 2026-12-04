/// Deterministic FFmpeg 7.1.5 `loudnorm` filter-string compiler.
/// Web-safe: no dart:io.
library;

import '../platform_loudness.dart';
import 'loudness_conform_preset.dart';
import 'loudness_conform_units.dart';

/// First-pass measurement filter and second-pass linear `loudnorm`
/// filter compiled with a fixed parameter order.
///
/// The second-pass string is composed through the existing
/// [LoudnormParameters] key order (`I`, `TP`, `LRA`, `measured_I`,
/// `measured_LRA`, `measured_TP`, `measured_thresh`, `offset`,
/// `linear`, `print_format`) so it stays consistent with the Phase
/// 6.04 / 12.01 compilers. The first-pass string omits measured_* and
/// uses [firstPassKeyOrder].
final class LoudnessConformFilterSpec {
  LoudnessConformFilterSpec({
    required this.firstPassFilter,
    required this.secondPassFilter,
  }) {
    requireNonEmpty(firstPassFilter, 'firstPassFilter');
    requireNonEmpty(secondPassFilter, 'secondPassFilter');
  }

  static const jsonKeys = <String>['firstPassFilter', 'secondPassFilter'];

  /// Fixed first-pass key order: targets plus `print_format=json`.
  static const firstPassKeyOrder = <String>['I', 'TP', 'LRA', 'print_format'];

  /// Fixed second-pass key order, reused from [LoudnormParameters].
  static const List<String> secondPassKeyOrder = LoudnormParameters.keyOrder;

  /// Measurement-only `loudnorm=...` string (no measured_* keys).
  final String firstPassFilter;

  /// Linear second-pass `loudnorm=...` string with measured_* filled in.
  final String secondPassFilter;

  static LoudnessConformFilterSpec compile({
    required LoudnessConformPreset preset,
    required double measuredIntegratedLufs,
    required double measuredLra,
    required double measuredTruePeakDbTp,
    required double measuredThreshLufs,
    double offset = 0.0,
    bool linear = true,
  }) {
    return LoudnessConformFilterSpec(
      firstPassFilter: compileFirstPass(preset),
      secondPassFilter: compileSecondPass(
        preset: preset,
        measuredIntegratedLufs: measuredIntegratedLufs,
        measuredLra: measuredLra,
        measuredTruePeakDbTp: measuredTruePeakDbTp,
        measuredThreshLufs: measuredThreshLufs,
        offset: offset,
        linear: linear,
      ),
    );
  }

  /// `loudnorm=I=...:TP=...:LRA=...:print_format=json`
  static String compileFirstPass(LoudnessConformPreset preset) {
    final fields = <String, String>{
      'I': formatLoudnormTarget(preset.targetIntegratedLufs),
      'TP': formatLoudnormTarget(preset.truePeakCeilingDbTp),
      'LRA': formatLoudnormTarget(preset.loudnormTargetLra),
      'print_format': 'json',
    };
    final args = [for (final key in firstPassKeyOrder) '$key=${fields[key]}']
        .join(':');
    return 'loudnorm=$args';
  }

  /// Two-pass linear `loudnorm` with measured_* and `linear=true`.
  ///
  /// Measured values are clamped into the FFmpeg 7.1.5 legal ranges
  /// before formatting so the filter is always accepted by the
  /// binary; the unclamped figures stay on the plan input.
  static String compileSecondPass({
    required LoudnessConformPreset preset,
    required double measuredIntegratedLufs,
    required double measuredLra,
    required double measuredTruePeakDbTp,
    required double measuredThreshLufs,
    double offset = 0.0,
    bool linear = true,
  }) {
    final parameters = LoudnormParameters(
      fields: Map<String, String>.unmodifiable({
        'I': formatLoudnormTarget(preset.targetIntegratedLufs),
        'TP': formatLoudnormTarget(preset.truePeakCeilingDbTp),
        'LRA': formatLoudnormTarget(preset.loudnormTargetLra),
        'measured_I': formatLoudnormMeasured(
          clampMeasuredIntegratedLufs(measuredIntegratedLufs),
        ),
        'measured_LRA': formatLoudnormMeasured(clampMeasuredLra(measuredLra)),
        'measured_TP': formatLoudnormMeasured(
          clampMeasuredTruePeak(measuredTruePeakDbTp),
        ),
        'measured_thresh': formatLoudnormMeasured(
          clampMeasuredThresh(measuredThreshLufs),
        ),
        'offset': formatLoudnormMeasured(clampOffset(offset)),
        'linear': linear ? 'true' : 'false',
        'print_format': 'json',
      }),
    );
    return parameters.filterString;
  }

  Map<String, Object?> toJson() => {
    'firstPassFilter': firstPassFilter,
    'secondPassFilter': secondPassFilter,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static LoudnessConformFilterSpec fromJson(Map<String, Object?> json) {
    return LoudnessConformFilterSpec(
      firstPassFilter: requireJsonStringArg(json, 'firstPassFilter'),
      secondPassFilter: requireJsonStringArg(json, 'secondPassFilter'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LoudnessConformFilterSpec &&
        other.firstPassFilter == firstPassFilter &&
        other.secondPassFilter == secondPassFilter;
  }

  @override
  int get hashCode => Object.hash(firstPassFilter, secondPassFilter);
}
