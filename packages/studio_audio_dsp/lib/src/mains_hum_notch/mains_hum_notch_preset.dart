/// Built-in standalone mains-hum notch presets.
/// Web-safe: no dart:io.
library;

import 'mains_hum_notch_preset_id.dart';
import 'mains_hum_notch_units.dart';

/// A validated standalone mains-hum notch style: the catalogued
/// fundamental in Hertz, whether odd harmonics are stacked, and the
/// locked Q / mix.
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `hum_notch_50` — 50 Hz, no harmonics, width/Q=5, mix=1.
///   * `hum_notch_60` — 60 Hz, no harmonics, width/Q=5, mix=1.
///   * `hum_notch_50_harmonics` — 50 / 150 / 250 Hz, width/Q=5,
///     mix=1.
///   * `hum_notch_60_harmonics` — 60 / 180 / 300 Hz, width/Q=5,
///     mix=1.
///   * `report_only` — stored display defaults of 50.0 Hz,
///     harmonics off, width/Q 5.0, and mix 1.0 for inspection
///     only. The planner never emits `bandreject` and never
///     changes PCM. The applied fundamental on that empty path is
///     0 / unused.
///
/// Identifiers never reuse the occupied dialogue-cleanup preset
/// `outdoor_wind_rumble`, the rumble highpass ids `rumble_cut_40`
/// / `rumble_cut_80` / `rumble_cut_120`, or the hiss lowpass ids
/// `hiss_cut_8k` / `hiss_cut_10k` / `hiss_cut_12k`. None of these
/// presets use the FFmpeg `bandreject` default of 3000 Hz. Q and
/// mix are locked constants, not caller knobs.
final class MainsHumNotchPreset {
  MainsHumNotchPreset({
    required this.id,
    required double fundamentalHz,
    required this.includeOddHarmonics,
    required double width,
    required double mix,
  }) : fundamentalHz = canonicalizeMainsHumNotchDouble(fundamentalHz),
       width = canonicalizeMainsHumNotchDouble(width),
       mix = canonicalizeMainsHumNotchDouble(mix) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'fundamentalHz',
    'includeOddHarmonics',
    'width',
    'mix',
    'reportsOnly',
  ];

  final MainsHumNotchPresetId id;

  /// Catalogued fundamental, in Hertz. The report-only preset
  /// stores 50.0 Hz for display and inspection; that value is
  /// never compiled into a filter.
  final double fundamentalHz;

  /// Whether the catalogued style stacks odd harmonics (3F, 5F).
  final bool includeOddHarmonics;

  /// Locked `bandreject` width (Q=5). Not a caller knob.
  final double width;

  /// Locked `bandreject` mix (1.0). Not a caller knob.
  final double mix;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a bandreject filter.
  bool get reportsOnly => id.reportsOnly;

  /// 50 Hz fundamental, no harmonics.
  static final humNotch50 = MainsHumNotchPreset(
    id: MainsHumNotchPresetId.humNotch50,
    fundamentalHz: mainsHumNotchHz50,
    includeOddHarmonics: false,
    width: mainsHumNotchWidth,
    mix: mainsHumNotchMix,
  );

  /// 60 Hz fundamental, no harmonics.
  static final humNotch60 = MainsHumNotchPreset(
    id: MainsHumNotchPresetId.humNotch60,
    fundamentalHz: mainsHumNotchHz60,
    includeOddHarmonics: false,
    width: mainsHumNotchWidth,
    mix: mainsHumNotchMix,
  );

  /// 50 / 150 / 250 Hz odd-harmonic chain.
  static final humNotch50Harmonics = MainsHumNotchPreset(
    id: MainsHumNotchPresetId.humNotch50Harmonics,
    fundamentalHz: mainsHumNotchHz50,
    includeOddHarmonics: true,
    width: mainsHumNotchWidth,
    mix: mainsHumNotchMix,
  );

  /// 60 / 180 / 300 Hz odd-harmonic chain.
  static final humNotch60Harmonics = MainsHumNotchPreset(
    id: MainsHumNotchPresetId.humNotch60Harmonics,
    fundamentalHz: mainsHumNotchHz60,
    includeOddHarmonics: true,
    width: mainsHumNotchWidth,
    mix: mainsHumNotchMix,
  );

  /// Report only: stored 50 Hz / harmonics off / Q=5 / mix 1.0 for
  /// inspection, no filter, no PCM change.
  static final reportOnly = MainsHumNotchPreset(
    id: MainsHumNotchPresetId.reportOnly,
    fundamentalHz: mainsHumNotchHz50,
    includeOddHarmonics: false,
    width: mainsHumNotchWidth,
    mix: mainsHumNotchMix,
  );

  static final List<MainsHumNotchPreset> catalog = <MainsHumNotchPreset>[
    humNotch50,
    humNotch60,
    humNotch50Harmonics,
    humNotch60Harmonics,
    reportOnly,
  ];

  static MainsHumNotchPreset byId(MainsHumNotchPresetId id) {
    switch (id) {
      case MainsHumNotchPresetId.humNotch50:
        return humNotch50;
      case MainsHumNotchPresetId.humNotch60:
        return humNotch60;
      case MainsHumNotchPresetId.humNotch50Harmonics:
        return humNotch50Harmonics;
      case MainsHumNotchPresetId.humNotch60Harmonics:
        return humNotch60Harmonics;
      case MainsHumNotchPresetId.reportOnly:
        return reportOnly;
    }
  }

  static MainsHumNotchPreset fromId(String id) =>
      byId(MainsHumNotchPresetId.fromId(id));

  void _validate() {
    requireFinite(fundamentalHz, 'fundamentalHz');
    if (!reportsOnly) {
      if (!nearlyEqual(fundamentalHz, mainsHumNotchHz50) &&
          !nearlyEqual(fundamentalHz, mainsHumNotchHz60)) {
        throw ArgumentError.value(
          fundamentalHz,
          'fundamentalHz',
          'must be 50.0 or 60.0 Hz',
        );
      }
    }
    if (id.includesOddHarmonics != includeOddHarmonics && !reportsOnly) {
      throw ArgumentError.value(
        includeOddHarmonics,
        'includeOddHarmonics',
        'must match preset id ${id.id}',
      );
    }
    if (!nearlyEqual(width, mainsHumNotchWidth)) {
      throw ArgumentError.value(
        width,
        'width',
        'must be the locked Q of $mainsHumNotchWidth',
      );
    }
    if (!nearlyEqual(mix, mainsHumNotchMix)) {
      throw ArgumentError.value(
        mix,
        'mix',
        'must be the locked mix of $mainsHumNotchMix',
      );
    }
    if (nearlyEqual(fundamentalHz, mainsHumNotchFfmpegDefaultFrequencyHz)) {
      throw ArgumentError.value(
        fundamentalHz,
        'fundamentalHz',
        'must not use the FFmpeg bandreject default of '
            '$mainsHumNotchFfmpegDefaultFrequencyHz Hz as a mains preset',
      );
    }
    if (isForbiddenPresetId(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied cleanup, rumble, or hiss preset id',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'fundamentalHz': fundamentalHz,
    'includeOddHarmonics': includeOddHarmonics,
    'width': width,
    'mix': mix,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static MainsHumNotchPreset fromJson(Map<String, Object?> json) {
    final id = MainsHumNotchPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = MainsHumNotchPreset(
      id: id,
      fundamentalHz: requireJsonFiniteArg(json, 'fundamentalHz'),
      includeOddHarmonics: requireJsonBoolArg(json, 'includeOddHarmonics'),
      width: requireJsonFiniteArg(json, 'width'),
      mix: requireJsonFiniteArg(json, 'mix'),
    );
    final reportsOnly = requireJsonBoolArg(json, 'reportsOnly');
    if (reportsOnly != preset.reportsOnly) {
      throw ArgumentError.value(
        reportsOnly,
        'reportsOnly',
        'must match computed value ${preset.reportsOnly}',
      );
    }
    return preset;
  }

  @override
  bool operator ==(Object other) {
    return other is MainsHumNotchPreset &&
        other.id == id &&
        other.fundamentalHz == fundamentalHz &&
        other.includeOddHarmonics == includeOddHarmonics &&
        other.width == width &&
        other.mix == mix;
  }

  @override
  int get hashCode =>
      Object.hash(id, fundamentalHz, includeOddHarmonics, width, mix);
}
