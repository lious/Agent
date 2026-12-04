/// Built-in standalone hiss lowpass presets.
/// Web-safe: no dart:io.
library;

import 'hiss_lowpass_preset_id.dart';
import 'hiss_lowpass_units.dart';

/// A validated standalone hiss lowpass style: the catalogued
/// cutoff in Hertz, pole count, and mix.
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `hiss_cut_8k` — cutoff 8000 Hz, poles=2, mix=1.
///   * `hiss_cut_10k` — cutoff 10000 Hz, poles=2, mix=1.
///   * `hiss_cut_12k` — cutoff 12000 Hz, poles=2, mix=1.
///   * `report_only` — stored display defaults of cutoff 10000.0 Hz,
///     poles 2, and mix 1.0 for inspection only. The planner never
///     emits `lowpass` and never changes PCM. The applied cutoff
///     on that empty path is 0 / unused.
///
/// Identifiers never reuse the occupied dialogue-cleanup preset
/// `outdoor_wind_rumble` or the rumble highpass ids `rumble_cut_40`
/// / `rumble_cut_80` / `rumble_cut_120`. None of these presets use
/// the FFmpeg `lowpass` default of 500 Hz.
final class HissLowpassPreset {
  HissLowpassPreset({
    required this.id,
    required double cutoffHz,
    required this.poles,
    required double mix,
  }) : cutoffHz = canonicalizeHissLowpassDouble(cutoffHz),
       mix = canonicalizeHissLowpassDouble(mix) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'cutoffHz',
    'poles',
    'mix',
    'reportsOnly',
  ];

  final HissLowpassPresetId id;

  /// Catalogued cutoff, in Hertz. The report-only preset stores
  /// 10000.0 Hz for display and inspection; that value is never
  /// compiled into a filter.
  final double cutoffHz;

  /// Catalogued pole count. Must be 1 or 2.
  final int poles;

  /// Catalogued mix in 0..1.
  final double mix;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a lowpass filter.
  bool get reportsOnly => id.reportsOnly;

  /// 8000 Hz, 2-pole hiss cut.
  static final hissCut8k = HissLowpassPreset(
    id: HissLowpassPresetId.hissCut8k,
    cutoffHz: hissLowpassCut8kHz,
    poles: hissLowpassDefaultPoles,
    mix: hissLowpassDefaultMix,
  );

  /// 10000 Hz, 2-pole hiss cut.
  static final hissCut10k = HissLowpassPreset(
    id: HissLowpassPresetId.hissCut10k,
    cutoffHz: hissLowpassCut10kHz,
    poles: hissLowpassDefaultPoles,
    mix: hissLowpassDefaultMix,
  );

  /// 12000 Hz, 2-pole hiss cut.
  static final hissCut12k = HissLowpassPreset(
    id: HissLowpassPresetId.hissCut12k,
    cutoffHz: hissLowpassCut12kHz,
    poles: hissLowpassDefaultPoles,
    mix: hissLowpassDefaultMix,
  );

  /// Report only: stored 10000 Hz / 2 poles / mix 1.0 for inspection,
  /// no filter, no PCM change.
  static final reportOnly = HissLowpassPreset(
    id: HissLowpassPresetId.reportOnly,
    cutoffHz: hissLowpassCut10kHz,
    poles: hissLowpassDefaultPoles,
    mix: hissLowpassDefaultMix,
  );

  static final List<HissLowpassPreset> catalog = <HissLowpassPreset>[
    hissCut8k,
    hissCut10k,
    hissCut12k,
    reportOnly,
  ];

  static HissLowpassPreset byId(HissLowpassPresetId id) {
    switch (id) {
      case HissLowpassPresetId.hissCut8k:
        return hissCut8k;
      case HissLowpassPresetId.hissCut10k:
        return hissCut10k;
      case HissLowpassPresetId.hissCut12k:
        return hissCut12k;
      case HissLowpassPresetId.reportOnly:
        return reportOnly;
    }
  }

  static HissLowpassPreset fromId(String id) =>
      byId(HissLowpassPresetId.fromId(id));

  void _validate() {
    requireFinite(cutoffHz, 'cutoffHz');
    if (!reportsOnly) {
      if (cutoffHz < hissLowpassCutoffHzMin ||
          cutoffHz > hissLowpassCutoffHzMax) {
        throw ArgumentError.value(
          cutoffHz,
          'cutoffHz',
          'must be in $hissLowpassCutoffHzMin..$hissLowpassCutoffHzMax',
        );
      }
    } else {
      requireFinite(cutoffHz, 'cutoffHz');
    }
    if (!isLegalPoles(poles)) {
      throw ArgumentError.value(poles, 'poles', 'must be 1 or 2');
    }
    requireInRange(mix, 'mix', hissLowpassMixMin, hissLowpassMixMax);
    if (nearlyEqual(cutoffHz, hissLowpassFfmpegDefaultCutoffHz)) {
      throw ArgumentError.value(
        cutoffHz,
        'cutoffHz',
        'must not use the FFmpeg lowpass default of '
            '$hissLowpassFfmpegDefaultCutoffHz Hz as a hiss preset',
      );
    }
    if (id.id == hissLowpassForbiddenDialogueCleanupPresetId) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse the occupied dialogue-cleanup preset '
            '$hissLowpassForbiddenDialogueCleanupPresetId',
      );
    }
    if (hissLowpassForbiddenRumblePresetIds.contains(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied rumble highpass preset id',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'cutoffHz': cutoffHz,
    'poles': poles,
    'mix': mix,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static HissLowpassPreset fromJson(Map<String, Object?> json) {
    final id = HissLowpassPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = HissLowpassPreset(
      id: id,
      cutoffHz: requireJsonFiniteArg(json, 'cutoffHz'),
      poles: requireJsonIntArg(json, 'poles'),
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
    return other is HissLowpassPreset &&
        other.id == id &&
        other.cutoffHz == cutoffHz &&
        other.poles == poles &&
        other.mix == mix;
  }

  @override
  int get hashCode => Object.hash(id, cutoffHz, poles, mix);
}
