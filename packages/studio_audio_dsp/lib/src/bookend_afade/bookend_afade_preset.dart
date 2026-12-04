/// Built-in program bookend afade presets.
/// Web-safe: no dart:io.
library;

import 'bookend_afade_curve.dart';
import 'bookend_afade_preset_id.dart';
import 'bookend_afade_units.dart';

/// A validated program-level bookend afade style: fade-in / fade-out
/// durations, curve, and the duration-error tolerance the E2E
/// pass/fail check uses.
///
/// Documented defaults (units taken from `ffmpeg -h filter=afade`
/// on this 7.1.5 binary: durations in seconds, `curve` named):
///   * `soft_hsin_inout` — 0.50 s in + 0.50 s out, `curve=hsin`,
///     5 ms tolerance.
///   * `linear_tri_inout` — 0.50 s in + 0.50 s out, `curve=tri`
///     (same durations as soft; only the curve differs), 5 ms
///     tolerance.
///   * `music_exp_out` — fade-in 0, fade-out 1.50 s, `curve=exp`
///     only (no in stage), 5 ms tolerance.
///   * `report_only` — 0.50 / 0.50 / `hsin` stored for documentation
///     and inspection only. The planner never emits `afade` and
///     never changes PCM.
final class BookendAfadePreset {
  BookendAfadePreset({
    required this.id,
    required double fadeInSec,
    required double fadeOutSec,
    required this.curve,
    required double durationToleranceSec,
  }) : fadeInSec = canonicalizeBookendAfadeDouble(fadeInSec),
       fadeOutSec = canonicalizeBookendAfadeDouble(fadeOutSec),
       durationToleranceSec = canonicalizeBookendAfadeDouble(
         durationToleranceSec,
       ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'fadeInSec',
    'fadeOutSec',
    'curve',
    'durationToleranceSec',
    'reportsOnly',
  ];

  final BookendAfadePresetId id;

  /// Fade-in duration, in seconds. Zero means no in stage.
  final double fadeInSec;

  /// Fade-out duration, in seconds. Zero means no out stage.
  final double fadeOutSec;

  /// FFmpeg 7.1.5 `afade` `curve`.
  final BookendAfadeCurve curve;

  /// Inclusive duration-error window used by the planner and E2E,
  /// in seconds. `afade` bookends do not change program length.
  final double durationToleranceSec;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a fade filter.
  bool get reportsOnly => id.reportsOnly;

  /// Soft half-sine bookends: 0.50 s in + 0.50 s out.
  static final softHsinInout = BookendAfadePreset(
    id: BookendAfadePresetId.softHsinInout,
    fadeInSec: bookendAfadeDefaultSoftSec,
    fadeOutSec: bookendAfadeDefaultSoftSec,
    curve: BookendAfadeCurve.hsin,
    durationToleranceSec: 0.005,
  );

  /// Linear triangle bookends: same 0.50 s durations, `curve=tri`.
  static final linearTriInout = BookendAfadePreset(
    id: BookendAfadePresetId.linearTriInout,
    fadeInSec: bookendAfadeDefaultSoftSec,
    fadeOutSec: bookendAfadeDefaultSoftSec,
    curve: BookendAfadeCurve.tri,
    durationToleranceSec: 0.005,
  );

  /// Music exponential fade-out only: 0 in + 1.50 s out, `curve=exp`.
  static final musicExpOut = BookendAfadePreset(
    id: BookendAfadePresetId.musicExpOut,
    fadeInSec: 0.0,
    fadeOutSec: bookendAfadeMusicExpOutSec,
    curve: BookendAfadeCurve.exp,
    durationToleranceSec: 0.005,
  );

  /// Report only: stored soft defaults for inspection, no fade.
  static final reportOnly = BookendAfadePreset(
    id: BookendAfadePresetId.reportOnly,
    fadeInSec: bookendAfadeDefaultSoftSec,
    fadeOutSec: bookendAfadeDefaultSoftSec,
    curve: BookendAfadeCurve.hsin,
    durationToleranceSec: 0.005,
  );

  static final List<BookendAfadePreset> catalog = <BookendAfadePreset>[
    softHsinInout,
    linearTriInout,
    musicExpOut,
    reportOnly,
  ];

  static BookendAfadePreset byId(BookendAfadePresetId id) {
    switch (id) {
      case BookendAfadePresetId.softHsinInout:
        return softHsinInout;
      case BookendAfadePresetId.linearTriInout:
        return linearTriInout;
      case BookendAfadePresetId.musicExpOut:
        return musicExpOut;
      case BookendAfadePresetId.reportOnly:
        return reportOnly;
    }
  }

  static BookendAfadePreset fromId(String id) =>
      byId(BookendAfadePresetId.fromId(id));

  void _validate() {
    requireInRange(
      fadeInSec,
      'fadeInSec',
      bookendAfadeTimeMin,
      bookendAfadeTimeMax,
    );
    requireInRange(
      fadeOutSec,
      'fadeOutSec',
      bookendAfadeTimeMin,
      bookendAfadeTimeMax,
    );
    requireInRange(
      durationToleranceSec,
      'durationToleranceSec',
      bookendAfadeToleranceAbsMin,
      bookendAfadeToleranceAbsMax,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'fadeInSec': fadeInSec,
    'fadeOutSec': fadeOutSec,
    'curve': curve.id,
    'durationToleranceSec': durationToleranceSec,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static BookendAfadePreset fromJson(Map<String, Object?> json) {
    final id = BookendAfadePresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = BookendAfadePreset(
      id: id,
      fadeInSec: requireJsonFiniteArg(json, 'fadeInSec'),
      fadeOutSec: requireJsonFiniteArg(json, 'fadeOutSec'),
      curve: BookendAfadeCurve.fromId(requireJsonStringArg(json, 'curve')),
      durationToleranceSec: requireJsonFiniteArg(json, 'durationToleranceSec'),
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
    return other is BookendAfadePreset &&
        other.id == id &&
        other.fadeInSec == fadeInSec &&
        other.fadeOutSec == fadeOutSec &&
        other.curve == curve &&
        other.durationToleranceSec == durationToleranceSec;
  }

  @override
  int get hashCode => Object.hash(
    id,
    fadeInSec,
    fadeOutSec,
    curve,
    durationToleranceSec,
  );
}
