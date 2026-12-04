/// Built-in standalone de-emphasis presets.
/// Web-safe: no dart:io.
library;

import 'aemphasis_preset_id.dart';
import 'aemphasis_units.dart';

/// A validated standalone de-emphasis style: the catalogued
/// curve type and mode.
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `deemph_cd` — `mode=reproduction`, `type=cd`.
///   * `deemph_riaa` — `mode=reproduction`, `type=riaa`.
///   * `deemph_75fm` — `mode=reproduction`, `type=75fm`.
///   * `deemph_50fm` — `mode=reproduction`, `type=50fm`.
///   * `report_only` — stored display defaults of `type=cd` and
///     `mode=reproduction` for inspection only. The planner never
///     emits `aemphasis` and never changes PCM. A bare
///     `aemphasis` is not a no-op on this binary.
///
/// Identifiers never reuse the occupied dialogue-cleanup preset
/// `outdoor_wind_rumble`, the rumble highpass ids `rumble_cut_*`,
/// the hiss lowpass ids `hiss_cut_*`, or the mains-hum ids
/// `hum_notch_*`. This phase does not provide `mode=production`
/// as an apply preset.
final class AemphasisPreset {
  AemphasisPreset({required this.id, required this.type, required this.mode}) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'type',
    'mode',
    'reportsOnly',
  ];

  final AemphasisPresetId id;

  /// Catalogued curve type. The report-only preset stores `cd`
  /// for display and inspection; that value is never compiled
  /// into a filter on the report-only path.
  final String type;

  /// Catalogued mode. Apply presets always store `reproduction`.
  /// The report-only preset stores the same documented default
  /// for inspection; it is never compiled into a filter.
  final String mode;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit an aemphasis filter.
  bool get reportsOnly => id.reportsOnly;

  /// CD de-emphasis (`mode=reproduction`, `type=cd`).
  static final deemphCd = AemphasisPreset(
    id: AemphasisPresetId.deemphCd,
    type: aemphasisDefaultType,
    mode: aemphasisDefaultMode,
  );

  /// RIAA de-emphasis (`mode=reproduction`, `type=riaa`).
  static final deemphRiaa = AemphasisPreset(
    id: AemphasisPresetId.deemphRiaa,
    type: 'riaa',
    mode: aemphasisDefaultMode,
  );

  /// 75 µs FM de-emphasis (`mode=reproduction`, `type=75fm`).
  static final deemph75fm = AemphasisPreset(
    id: AemphasisPresetId.deemph75fm,
    type: '75fm',
    mode: aemphasisDefaultMode,
  );

  /// 50 µs FM de-emphasis (`mode=reproduction`, `type=50fm`).
  static final deemph50fm = AemphasisPreset(
    id: AemphasisPresetId.deemph50fm,
    type: '50fm',
    mode: aemphasisDefaultMode,
  );

  /// Report only: stored `cd` / `reproduction` for inspection,
  /// no filter, no PCM change.
  static final reportOnly = AemphasisPreset(
    id: AemphasisPresetId.reportOnly,
    type: aemphasisDefaultType,
    mode: aemphasisDefaultMode,
  );

  static final List<AemphasisPreset> catalog = <AemphasisPreset>[
    deemphCd,
    deemphRiaa,
    deemph75fm,
    deemph50fm,
    reportOnly,
  ];

  static AemphasisPreset byId(AemphasisPresetId id) {
    switch (id) {
      case AemphasisPresetId.deemphCd:
        return deemphCd;
      case AemphasisPresetId.deemphRiaa:
        return deemphRiaa;
      case AemphasisPresetId.deemph75fm:
        return deemph75fm;
      case AemphasisPresetId.deemph50fm:
        return deemph50fm;
      case AemphasisPresetId.reportOnly:
        return reportOnly;
    }
  }

  static AemphasisPreset fromId(String id) =>
      byId(AemphasisPresetId.fromId(id));

  void _validate() {
    requireNonEmpty(type, 'type');
    requireNonEmpty(mode, 'mode');
    if (!reportsOnly) {
      if (!isAcceptedApplyType(type)) {
        throw ArgumentError.value(
          type,
          'type',
          'must be cd, riaa, 75fm, or 50fm',
        );
      }
      if (!isReproductionMode(mode)) {
        throw ArgumentError.value(
          mode,
          'mode',
          'apply presets must use mode=reproduction',
        );
      }
    }
    if (isProductionMode(mode) && !reportsOnly) {
      throw ArgumentError.value(
        mode,
        'mode',
        'must not use mode=production as an apply preset',
      );
    }
    if (isForbiddenPresetId(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied cleanup, rumble, hiss, or hum '
            'preset id',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'type': type,
    'mode': mode,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AemphasisPreset fromJson(Map<String, Object?> json) {
    final id = AemphasisPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = AemphasisPreset(
      id: id,
      type: requireJsonStringArg(json, 'type'),
      mode: requireJsonStringArg(json, 'mode'),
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
    return other is AemphasisPreset &&
        other.id == id &&
        other.type == type &&
        other.mode == mode;
  }

  @override
  int get hashCode => Object.hash(id, type, mode);
}
