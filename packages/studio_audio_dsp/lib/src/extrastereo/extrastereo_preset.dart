/// Built-in standalone stereo-widen presets.
/// Web-safe: no dart:io.
library;

import 'extrastereo_preset_id.dart';
import 'extrastereo_units.dart';

/// A validated standalone stereo-widen style: the catalogued
/// difference coefficient `m` and clipping flag `c`.
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `stereo_widen_mild` — `m=1.5`, `c=1`.
///   * `stereo_widen_strong` — `m=2.5`, `c=1`. `m=2.5` is this
///     binary's default; the locked graph still writes both keys.
///   * `report_only` — stored display defaults of `m=2.5` and
///     `c=1` for inspection only. The planner never emits
///     `extrastereo` and never changes PCM. A bare
///     `extrastereo` is not a no-op on this binary.
///
/// Identifiers never reuse the occupied de-emphasis preset ids
/// `deemph_*`, the dialogue-cleanup preset
/// `outdoor_wind_rumble`, the rumble highpass ids `rumble_cut_*`,
/// the hiss lowpass ids `hiss_cut_*`, or the mains-hum ids
/// `hum_notch_*`. Presets do not use a negative `m`.
final class ExtrastereoPreset {
  ExtrastereoPreset({required this.id, required this.m, required this.c}) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'm',
    'c',
    'reportsOnly',
  ];

  final ExtrastereoPresetId id;

  /// Catalogued difference coefficient. The report-only preset
  /// stores the documented default `2.5` for display and
  /// inspection; that value is never compiled into a filter on
  /// the report-only path.
  final double m;

  /// Catalogued clipping flag. Apply presets always store `1`.
  /// The report-only preset stores the same documented default
  /// for inspection; it is never compiled into a filter.
  final int c;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit an extrastereo filter.
  bool get reportsOnly => id.reportsOnly;

  /// Mild stereo widen (`m=1.5`, `c=1`).
  static final stereoWidenMild = ExtrastereoPreset(
    id: ExtrastereoPresetId.stereoWidenMild,
    m: extrastereoMildM,
    c: extrastereoDefaultC,
  );

  /// Strong stereo widen (`m=2.5`, `c=1`).
  static final stereoWidenStrong = ExtrastereoPreset(
    id: ExtrastereoPresetId.stereoWidenStrong,
    m: extrastereoStrongM,
    c: extrastereoDefaultC,
  );

  /// Report only: stored `m=2.5` / `c=1` for inspection, no
  /// filter, no PCM change.
  static final reportOnly = ExtrastereoPreset(
    id: ExtrastereoPresetId.reportOnly,
    m: extrastereoDefaultM,
    c: extrastereoDefaultC,
  );

  static final List<ExtrastereoPreset> catalog = <ExtrastereoPreset>[
    stereoWidenMild,
    stereoWidenStrong,
    reportOnly,
  ];

  static ExtrastereoPreset byId(ExtrastereoPresetId id) {
    switch (id) {
      case ExtrastereoPresetId.stereoWidenMild:
        return stereoWidenMild;
      case ExtrastereoPresetId.stereoWidenStrong:
        return stereoWidenStrong;
      case ExtrastereoPresetId.reportOnly:
        return reportOnly;
    }
  }

  static ExtrastereoPreset fromId(String id) =>
      byId(ExtrastereoPresetId.fromId(id));

  void _validate() {
    requireFinite(m, 'm');
    if (c != extrastereoDefaultC) {
      throw ArgumentError.value(
        c,
        'c',
        'presets must store c=$extrastereoDefaultC',
      );
    }
    if (!reportsOnly) {
      if (!isLegalApplyM(m)) {
        throw ArgumentError.value(
          m,
          'm',
          'apply presets must use 1 < m ≤ $extrastereoMMax',
        );
      }
    }
    if (isForbiddenPresetId(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied deemph, cleanup, rumble, hiss, '
            'or hum preset id',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'm': m,
    'c': c,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ExtrastereoPreset fromJson(Map<String, Object?> json) {
    final id = ExtrastereoPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = ExtrastereoPreset(
      id: id,
      m: requireJsonFiniteArg(json, 'm'),
      c: requireJsonIntArg(json, 'c'),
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
    return other is ExtrastereoPreset &&
        other.id == id &&
        other.m == m &&
        other.c == c;
  }

  @override
  int get hashCode => Object.hash(id, m, c);
}
