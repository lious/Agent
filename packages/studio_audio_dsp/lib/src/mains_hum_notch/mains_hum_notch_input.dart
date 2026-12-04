/// Planner input: sample rate, channels, program duration, optional
/// mains fundamental, and optional odd-harmonics flag.
/// Web-safe: no dart:io.
library;

import 'mains_hum_notch_units.dart';

/// Everything [MainsHumNotchPlanner] needs to compile a
/// `bandreject` graph. The planner never reads the clock, never
/// uses a RNG, never opens media, never forges hum-detection
/// timestamps, and never reads a dialogue-cleanup diagnostic
/// profile. Optional [fundamentalHz] or [includeOddHarmonics]
/// override the preset defaults when non-null.
///
/// Q (`width=5.0`) and `mix=1.0` are locked constants in this
/// increment and are not caller knobs. Session geometry and
/// frequency-window policy are applied by the planner as structured
/// errors or clamp warnings, not by silently rewriting this input.
/// Invalid values are therefore stored as given so the planner can
/// return an empty graph plus a clear error code.
final class MainsHumNotchInput {
  MainsHumNotchInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? fundamentalHz,
    this.includeOddHarmonics,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? mainsHumNotchDefaultSampleRateHz,
       channelCount = channelCount ?? mainsHumNotchDefaultChannelCount,
       inputIndex = inputIndex ?? 0,
       fundamentalHz = canonicalizeOptionalIfFinite(fundamentalHz);

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'fundamentalHz',
    'includeOddHarmonics',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional mains-fundamental override, in Hertz. When null the
  /// preset fundamental is used. Window policy (clamp of finite
  /// in-window values that are not exact 50.0 / 60.0, refusal of
  /// values outside both windows including 0 / 55 / 3000 or
  /// non-finite values, and `frequency_above_nyquist` when the
  /// resolved fundamental is not strictly below `sr/2`) is applied
  /// by the planner.
  final double? fundamentalHz;

  /// Optional odd-harmonics override. When null the preset flag is
  /// used. True stacks 3F and 5F on the resolved fundamental,
  /// omitting any harmonic that is not strictly below Nyquist.
  final bool? includeOddHarmonics;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'fundamentalHz': fundamentalHz,
    'includeOddHarmonics': includeOddHarmonics,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static MainsHumNotchInput fromJson(Map<String, Object?> json) {
    return MainsHumNotchInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      fundamentalHz: optionalJsonFiniteOrNonFiniteArg(json, 'fundamentalHz'),
      includeOddHarmonics: optionalJsonBoolArg(json, 'includeOddHarmonics'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MainsHumNotchInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.fundamentalHz == fundamentalHz &&
        other.includeOddHarmonics == includeOddHarmonics;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    fundamentalHz,
    includeOddHarmonics,
  );
}
