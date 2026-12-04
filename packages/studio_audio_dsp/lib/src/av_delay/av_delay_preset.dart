/// Built-in generic A/V delay presets.
/// Web-safe: no dart:io.
library;

import 'av_delay_preset_id.dart';
import 'av_delay_units.dart';

/// A validated generic A/V delay style: the catalogued uniform delay
/// in milliseconds and the first-peak shift tolerance the E2E
/// pass/fail check uses.
///
/// Compensation direction (口播补偿方向): each applying preset stores
/// a **positive** audio delay. The planner shifts audio later
/// relative to picture by that many milliseconds — the common
/// talk-track compensation when the picture path is later than the
/// audio path. It does not pull already-late audio earlier.
///
/// Documented defaults (units locked on this 7.1.5 binary: delays
/// are milliseconds; compiled graphs always use an `ms` suffix):
///   * `audio_lag_40ms` — uniform +40 ms, `all=1`, 1 ms tolerance.
///   * `audio_lag_80ms` — uniform +80 ms, `all=1`, 1 ms tolerance.
///   * `stereo_uniform_20ms` — uniform +20 ms with the locked
///     `delays=20.0ms:all=1` syntax (applies to both stereo
///     channels, and to any other layout via `all=1`), 1 ms
///     tolerance.
///   * `report_only` — stored delay of 0 ms for documentation and
///     inspection only. The planner never emits `adelay` and never
///     changes PCM.
final class AvDelayPreset {
  AvDelayPreset({
    required this.id,
    required double delayMs,
    required double shiftToleranceSec,
  }) : delayMs = canonicalizeAvDelayDouble(delayMs),
       shiftToleranceSec = canonicalizeAvDelayDouble(shiftToleranceSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'delayMs',
    'shiftToleranceSec',
    'reportsOnly',
  ];

  final AvDelayPresetId id;

  /// Catalogued uniform delay, in milliseconds. Zero is stored on
  /// the report-only preset for inspection and is never compiled
  /// into a no-op `adelay=0`.
  final double delayMs;

  /// Inclusive first-peak / zero-crossing shift window used by the
  /// planner and E2E, in seconds.
  final double shiftToleranceSec;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a delay filter.
  bool get reportsOnly => id.reportsOnly;

  /// Talk-track compensation: uniform +40 ms audio delay.
  static final audioLag40ms = AvDelayPreset(
    id: AvDelayPresetId.audioLag40ms,
    delayMs: avDelayAudioLag40Ms,
    shiftToleranceSec: avDelayDefaultToleranceSec,
  );

  /// Talk-track compensation: uniform +80 ms audio delay.
  static final audioLag80ms = AvDelayPreset(
    id: AvDelayPresetId.audioLag80ms,
    delayMs: avDelayAudioLag80Ms,
    shiftToleranceSec: avDelayDefaultToleranceSec,
  );

  /// Uniform +20 ms, locked as `delays=20.0ms:all=1`.
  static final stereoUniform20ms = AvDelayPreset(
    id: AvDelayPresetId.stereoUniform20ms,
    delayMs: avDelayStereoUniform20Ms,
    shiftToleranceSec: avDelayDefaultToleranceSec,
  );

  /// Report only: stored 0 ms for inspection, no filter, no PCM change.
  static final reportOnly = AvDelayPreset(
    id: AvDelayPresetId.reportOnly,
    delayMs: 0.0,
    shiftToleranceSec: avDelayDefaultToleranceSec,
  );

  static final List<AvDelayPreset> catalog = <AvDelayPreset>[
    audioLag40ms,
    audioLag80ms,
    stereoUniform20ms,
    reportOnly,
  ];

  static AvDelayPreset byId(AvDelayPresetId id) {
    switch (id) {
      case AvDelayPresetId.audioLag40ms:
        return audioLag40ms;
      case AvDelayPresetId.audioLag80ms:
        return audioLag80ms;
      case AvDelayPresetId.stereoUniform20ms:
        return stereoUniform20ms;
      case AvDelayPresetId.reportOnly:
        return reportOnly;
    }
  }

  static AvDelayPreset fromId(String id) => byId(AvDelayPresetId.fromId(id));

  void _validate() {
    requireFinite(delayMs, 'delayMs');
    if (delayMs < avDelayMsMin || delayMs > avDelayMsMax) {
      throw ArgumentError.value(
        delayMs,
        'delayMs',
        'must be in $avDelayMsMin..$avDelayMsMax',
      );
    }
    requireInRange(
      shiftToleranceSec,
      'shiftToleranceSec',
      avDelayToleranceAbsMin,
      avDelayToleranceAbsMax,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'delayMs': delayMs,
    'shiftToleranceSec': shiftToleranceSec,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AvDelayPreset fromJson(Map<String, Object?> json) {
    final id = AvDelayPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = AvDelayPreset(
      id: id,
      delayMs: requireJsonFiniteArg(json, 'delayMs'),
      shiftToleranceSec: requireJsonFiniteArg(json, 'shiftToleranceSec'),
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
    return other is AvDelayPreset &&
        other.id == id &&
        other.delayMs == delayMs &&
        other.shiftToleranceSec == shiftToleranceSec;
  }

  @override
  int get hashCode => Object.hash(id, delayMs, shiftToleranceSec);
}
