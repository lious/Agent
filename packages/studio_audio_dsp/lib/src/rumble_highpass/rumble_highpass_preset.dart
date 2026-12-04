/// Built-in standalone rumble highpass presets.
/// Web-safe: no dart:io.
library;

import 'rumble_highpass_preset_id.dart';
import 'rumble_highpass_units.dart';

/// A validated standalone rumble highpass style: the catalogued
/// cutoff in Hertz, pole count, and mix.
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `rumble_cut_40` — cutoff 40 Hz, poles=2, mix=1.
///   * `rumble_cut_80` — cutoff 80 Hz, poles=2, mix=1.
///   * `rumble_cut_120` — cutoff 120 Hz, poles=2, mix=1.
///   * `report_only` — stored display defaults of cutoff 80.0 Hz,
///     poles 2, and mix 1.0 for inspection only. The planner never
///     emits `highpass` and never changes PCM. The applied cutoff
///     on that empty path is 0 / unused.
///
/// Identifiers never reuse the occupied dialogue-cleanup preset
/// `outdoor_wind_rumble`. None of these presets use the FFmpeg
/// `highpass` default of 3000 Hz.
final class RumbleHighpassPreset {
  RumbleHighpassPreset({
    required this.id,
    required double cutoffHz,
    required this.poles,
    required double mix,
  }) : cutoffHz = canonicalizeRumbleHighpassDouble(cutoffHz),
       mix = canonicalizeRumbleHighpassDouble(mix) {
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

  final RumbleHighpassPresetId id;

  /// Catalogued cutoff, in Hertz. The report-only preset stores
  /// 80.0 Hz for display and inspection; that value is never
  /// compiled into a filter.
  final double cutoffHz;

  /// Catalogued pole count. Must be 1 or 2.
  final int poles;

  /// Catalogued mix in 0..1.
  final double mix;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a highpass filter.
  bool get reportsOnly => id.reportsOnly;

  /// 40 Hz, 2-pole rumble cut.
  static final rumbleCut40 = RumbleHighpassPreset(
    id: RumbleHighpassPresetId.rumbleCut40,
    cutoffHz: rumbleHighpassCut40Hz,
    poles: rumbleHighpassDefaultPoles,
    mix: rumbleHighpassDefaultMix,
  );

  /// 80 Hz, 2-pole rumble cut.
  static final rumbleCut80 = RumbleHighpassPreset(
    id: RumbleHighpassPresetId.rumbleCut80,
    cutoffHz: rumbleHighpassCut80Hz,
    poles: rumbleHighpassDefaultPoles,
    mix: rumbleHighpassDefaultMix,
  );

  /// 120 Hz, 2-pole rumble cut.
  static final rumbleCut120 = RumbleHighpassPreset(
    id: RumbleHighpassPresetId.rumbleCut120,
    cutoffHz: rumbleHighpassCut120Hz,
    poles: rumbleHighpassDefaultPoles,
    mix: rumbleHighpassDefaultMix,
  );

  /// Report only: stored 80 Hz / 2 poles / mix 1.0 for inspection,
  /// no filter, no PCM change.
  static final reportOnly = RumbleHighpassPreset(
    id: RumbleHighpassPresetId.reportOnly,
    cutoffHz: rumbleHighpassCut80Hz,
    poles: rumbleHighpassDefaultPoles,
    mix: rumbleHighpassDefaultMix,
  );

  static final List<RumbleHighpassPreset> catalog = <RumbleHighpassPreset>[
    rumbleCut40,
    rumbleCut80,
    rumbleCut120,
    reportOnly,
  ];

  static RumbleHighpassPreset byId(RumbleHighpassPresetId id) {
    switch (id) {
      case RumbleHighpassPresetId.rumbleCut40:
        return rumbleCut40;
      case RumbleHighpassPresetId.rumbleCut80:
        return rumbleCut80;
      case RumbleHighpassPresetId.rumbleCut120:
        return rumbleCut120;
      case RumbleHighpassPresetId.reportOnly:
        return reportOnly;
    }
  }

  static RumbleHighpassPreset fromId(String id) =>
      byId(RumbleHighpassPresetId.fromId(id));

  void _validate() {
    requireFinite(cutoffHz, 'cutoffHz');
    if (!reportsOnly) {
      if (cutoffHz < rumbleHighpassCutoffHzMin ||
          cutoffHz > rumbleHighpassCutoffHzMax) {
        throw ArgumentError.value(
          cutoffHz,
          'cutoffHz',
          'must be in $rumbleHighpassCutoffHzMin..$rumbleHighpassCutoffHzMax',
        );
      }
    } else {
      requireFinite(cutoffHz, 'cutoffHz');
    }
    if (!isLegalPoles(poles)) {
      throw ArgumentError.value(poles, 'poles', 'must be 1 or 2');
    }
    requireInRange(mix, 'mix', rumbleHighpassMixMin, rumbleHighpassMixMax);
    if (nearlyEqual(cutoffHz, rumbleHighpassFfmpegDefaultCutoffHz)) {
      throw ArgumentError.value(
        cutoffHz,
        'cutoffHz',
        'must not use the FFmpeg highpass default of '
            '$rumbleHighpassFfmpegDefaultCutoffHz Hz as a rumble preset',
      );
    }
    if (id.id == rumbleHighpassForbiddenDialogueCleanupPresetId) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse the occupied dialogue-cleanup preset '
            '$rumbleHighpassForbiddenDialogueCleanupPresetId',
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

  static RumbleHighpassPreset fromJson(Map<String, Object?> json) {
    final id = RumbleHighpassPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = RumbleHighpassPreset(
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
    return other is RumbleHighpassPreset &&
        other.id == id &&
        other.cutoffHz == cutoffHz &&
        other.poles == poles &&
        other.mix == mix;
  }

  @override
  int get hashCode => Object.hash(id, cutoffHz, poles, mix);
}
