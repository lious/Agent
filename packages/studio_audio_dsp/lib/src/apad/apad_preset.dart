/// Built-in standalone apad presets.
/// Web-safe: no dart:io.
library;

import 'apad_preset_id.dart';
import 'apad_units.dart';

/// A validated standalone program-silence-pad style: the
/// catalogued `pad_dur` or `whole_dur`.
///
/// Documented defaults (units locked on this 7.1.5 binary):
///   * `apad_1s` — `pad_dur=1` (workbench default suggestion).
///   * `apad_whole_4s` — `whole_dur=4`.
///   * `report_only` — stored inspection values equal to the
///     `apad_1s` pad for display only. The planner never emits
///     `apad` and never changes PCM. A bare `apad` is not a
///     no-op spelling and is never emitted on this path.
///
/// Identifiers never reuse the occupied dynaudnorm,
/// stereo-widen, de-emphasis, dialogue-cleanup, rumble, hiss,
/// or mains-hum preset ids.
final class ApadPreset {
  ApadPreset({
    required this.id,
    this.padDur,
    this.wholeDur,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'padDur',
    'wholeDur',
    'usesPadDur',
    'usesWholeDur',
    'reportsOnly',
  ];

  final ApadPresetId id;

  /// Catalogued pad duration in seconds. The report-only preset
  /// stores `1` for display and inspection; that value is never
  /// compiled into a filter on the report-only path. Null when
  /// this preset uses `whole_dur` instead.
  final double? padDur;

  /// Catalogued whole duration in seconds. Null when this preset
  /// uses `pad_dur` instead (or report-only display pad).
  final double? wholeDur;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit an apad filter.
  bool get reportsOnly => id.reportsOnly;

  /// True when the catalogued apply path uses `pad_dur`.
  bool get usesPadDur => id.usesPadDur;

  /// True when the catalogued apply path uses `whole_dur`.
  bool get usesWholeDur => id.usesWholeDur;

  /// One-second silence append (`pad_dur=1`).
  static final apad1s = ApadPreset(
    id: ApadPresetId.apad1s,
    padDur: apadPresetPadDur1s,
    wholeDur: null,
  );

  /// Four-second whole-duration target (`whole_dur=4`).
  static final apadWhole4s = ApadPreset(
    id: ApadPresetId.apadWhole4s,
    padDur: null,
    wholeDur: apadPresetWholeDur4s,
  );

  /// Report only: stored `pad_dur=1` for inspection, no filter,
  /// no PCM change.
  static final reportOnly = ApadPreset(
    id: ApadPresetId.reportOnly,
    padDur: apadPresetPadDur1s,
    wholeDur: null,
  );

  static final List<ApadPreset> catalog = <ApadPreset>[
    apad1s,
    apadWhole4s,
    reportOnly,
  ];

  static ApadPreset byId(ApadPresetId id) {
    switch (id) {
      case ApadPresetId.apad1s:
        return apad1s;
      case ApadPresetId.apadWhole4s:
        return apadWhole4s;
      case ApadPresetId.reportOnly:
        return reportOnly;
    }
  }

  static ApadPreset fromId(String id) => byId(ApadPresetId.fromId(id));

  void _validate() {
    if (isForbiddenPresetId(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied dynaudnorm, stereo-widen, deemph, '
            'cleanup, rumble, hiss, or hum preset id',
      );
    }
    if (reportsOnly) {
      if (padDur == null || wholeDur != null) {
        throw ArgumentError.value(
          {'padDur': padDur, 'wholeDur': wholeDur},
          'padDur/wholeDur',
          'report_only must store padDur for display and null wholeDur',
        );
      }
      requireFinite(padDur!, 'padDur');
      return;
    }
    if (usesPadDur) {
      if (padDur == null || wholeDur != null) {
        throw ArgumentError.value(
          {'padDur': padDur, 'wholeDur': wholeDur},
          'padDur/wholeDur',
          'pad_dur presets must store padDur only',
        );
      }
      requireFinite(padDur!, 'padDur');
      if (!isLegalPadDur(padDur!)) {
        throw ArgumentError.value(
          padDur,
          'padDur',
          'apply presets must use pad_dur > 0',
        );
      }
      return;
    }
    if (usesWholeDur) {
      if (wholeDur == null || padDur != null) {
        throw ArgumentError.value(
          {'padDur': padDur, 'wholeDur': wholeDur},
          'padDur/wholeDur',
          'whole_dur presets must store wholeDur only',
        );
      }
      requireFinite(wholeDur!, 'wholeDur');
      if (!wholeDur!.isFinite ||
          wholeDur! <= 0 ||
          wholeDur! > apadTimeMax) {
        throw ArgumentError.value(
          wholeDur,
          'wholeDur',
          'apply presets must use a positive whole_dur within the ceiling',
        );
      }
      return;
    }
    throw ArgumentError.value(id.id, 'id', 'unknown apply mode');
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'padDur': padDur,
    'wholeDur': wholeDur,
    'usesPadDur': usesPadDur,
    'usesWholeDur': usesWholeDur,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ApadPreset fromJson(Map<String, Object?> json) {
    final id = ApadPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = ApadPreset(
      id: id,
      padDur: optionalJsonFiniteArg(json, 'padDur'),
      wholeDur: optionalJsonFiniteArg(json, 'wholeDur'),
    );
    final usesPadDur = requireJsonBoolArg(json, 'usesPadDur');
    if (usesPadDur != preset.usesPadDur) {
      throw ArgumentError.value(
        usesPadDur,
        'usesPadDur',
        'must match computed value ${preset.usesPadDur}',
      );
    }
    final usesWholeDur = requireJsonBoolArg(json, 'usesWholeDur');
    if (usesWholeDur != preset.usesWholeDur) {
      throw ArgumentError.value(
        usesWholeDur,
        'usesWholeDur',
        'must match computed value ${preset.usesWholeDur}',
      );
    }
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
    return other is ApadPreset &&
        other.id == id &&
        other.padDur == padDur &&
        other.wholeDur == wholeDur;
  }

  @override
  int get hashCode => Object.hash(id, padDur, wholeDur);
}
