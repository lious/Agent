/// Built-in limiter-repair (adeclip) presets.
/// Web-safe: no dart:io.
library;

import 'adeclip_overlap_method.dart';
import 'adeclip_preset_id.dart';
import 'adeclip_units.dart';

/// A validated adeclip style: the FFmpeg 7.1.5 `adeclip` window,
/// overlap, autoregression order, threshold, histogram size,
/// overlap method, and the duration-error tolerance the E2E
/// pass/fail check uses.
///
/// Documented defaults (units taken from `ffmpeg -h filter=adeclip`
/// on this 7.1.5 binary: `window` in milliseconds, `overlap` /
/// `arorder` in percent of the window, `threshold` unitless with
/// higher values more sensitive, `hsize` unitless, `method` is
/// `add` or `save`):
///   * `dialogue_soft` — window 55 ms, overlap 75, arorder 8,
///     threshold 8 (lower / softer), hsize 1000, method `add`,
///     5 ms tolerance. A speech-friendly, less aggressive repair
///     for light dialogue clipping.
///   * `live_peak` — window 55 ms, overlap 80, arorder 10,
///     threshold 25 (higher / more aggressive), hsize 1000,
///     method `add`, 5 ms tolerance. Stronger recovery for live
///     peaks that hit the rails hard.
///   * `music_transient_safe` — window 55 ms, overlap 75,
///     arorder 16 (larger, to preserve transients), threshold 18
///     (higher), hsize 1000, method `add`, 5 ms tolerance.
///   * `report_only` — the 55 / 75 / 8 / 10 / 1000 / `add` filter
///     defaults are stored for documentation and inspection only.
///     The planner never emits `adeclip` and never changes PCM.
final class AdeclipPreset {
  AdeclipPreset({
    required this.id,
    required double windowMs,
    required double overlapPercent,
    required double arOrderPercent,
    required double threshold,
    required int hsize,
    required this.overlapMethod,
    required double durationToleranceSec,
  }) : windowMs = canonicalizeAdeclipDouble(windowMs),
       overlapPercent = canonicalizeAdeclipDouble(overlapPercent),
       arOrderPercent = canonicalizeAdeclipDouble(arOrderPercent),
       threshold = canonicalizeAdeclipDouble(threshold),
       hsize = requireHsize(hsize),
       durationToleranceSec = canonicalizeAdeclipDouble(durationToleranceSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'windowMs',
    'overlapPercent',
    'arOrderPercent',
    'threshold',
    'hsize',
    'overlapMethod',
    'durationToleranceSec',
    'reportsOnly',
  ];

  final AdeclipPresetId id;

  /// FFmpeg 7.1.5 `adeclip` `window`, in milliseconds.
  final double windowMs;

  /// FFmpeg 7.1.5 `adeclip` `overlap`, in percent of [windowMs].
  final double overlapPercent;

  /// FFmpeg 7.1.5 `adeclip` `arorder`, in percent of [windowMs].
  final double arOrderPercent;

  /// FFmpeg 7.1.5 `adeclip` `threshold`. Higher is more sensitive.
  final double threshold;

  /// FFmpeg 7.1.5 `adeclip` `hsize`.
  final int hsize;

  /// FFmpeg 7.1.5 `adeclip` `method`.
  final AdeclipOverlapMethod overlapMethod;

  /// Inclusive duration-error window used by the planner and E2E,
  /// in seconds. `adeclip` does not change duration.
  final double durationToleranceSec;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a repair filter.
  bool get reportsOnly => id.reportsOnly;

  /// Soft dialogue clip repair: medium window, lower threshold 8.
  static final dialogueSoft = AdeclipPreset(
    id: AdeclipPresetId.dialogueSoft,
    windowMs: 55,
    overlapPercent: 75,
    arOrderPercent: 8,
    threshold: 8,
    hsize: 1000,
    overlapMethod: AdeclipOverlapMethod.add,
    durationToleranceSec: 0.005,
  );

  /// Aggressive live-peak recovery: higher threshold 25.
  static final livePeak = AdeclipPreset(
    id: AdeclipPresetId.livePeak,
    windowMs: 55,
    overlapPercent: 80,
    arOrderPercent: 10,
    threshold: 25,
    hsize: 1000,
    overlapMethod: AdeclipOverlapMethod.add,
    durationToleranceSec: 0.005,
  );

  /// Music / transient-preserving: higher threshold 18, arorder 16.
  static final musicTransientSafe = AdeclipPreset(
    id: AdeclipPresetId.musicTransientSafe,
    windowMs: 55,
    overlapPercent: 75,
    arOrderPercent: 16,
    threshold: 18,
    hsize: 1000,
    overlapMethod: AdeclipOverlapMethod.add,
    durationToleranceSec: 0.005,
  );

  /// Report only: stored filter defaults, no repair, 5 ms tolerance.
  static final reportOnly = AdeclipPreset(
    id: AdeclipPresetId.reportOnly,
    windowMs: 55,
    overlapPercent: 75,
    arOrderPercent: 8,
    threshold: 10,
    hsize: 1000,
    overlapMethod: AdeclipOverlapMethod.add,
    durationToleranceSec: 0.005,
  );

  static final List<AdeclipPreset> catalog = <AdeclipPreset>[
    dialogueSoft,
    livePeak,
    musicTransientSafe,
    reportOnly,
  ];

  static AdeclipPreset byId(AdeclipPresetId id) {
    switch (id) {
      case AdeclipPresetId.dialogueSoft:
        return dialogueSoft;
      case AdeclipPresetId.livePeak:
        return livePeak;
      case AdeclipPresetId.musicTransientSafe:
        return musicTransientSafe;
      case AdeclipPresetId.reportOnly:
        return reportOnly;
    }
  }

  static AdeclipPreset fromId(String id) => byId(AdeclipPresetId.fromId(id));

  void _validate() {
    requireInRange(
      windowMs,
      'windowMs',
      adeclipWindowMsMin,
      adeclipWindowMsMax,
    );
    requireInRange(
      overlapPercent,
      'overlapPercent',
      adeclipOverlapPercentMin,
      adeclipOverlapPercentMax,
    );
    requireInRange(
      arOrderPercent,
      'arOrderPercent',
      adeclipArOrderPercentMin,
      adeclipArOrderPercentMax,
    );
    requireInRange(
      threshold,
      'threshold',
      adeclipThresholdMin,
      adeclipThresholdMax,
    );
    requireInRange(
      durationToleranceSec,
      'durationToleranceSec',
      adeclipToleranceAbsMin,
      adeclipToleranceAbsMax,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'windowMs': windowMs,
    'overlapPercent': overlapPercent,
    'arOrderPercent': arOrderPercent,
    'threshold': threshold,
    'hsize': hsize,
    'overlapMethod': overlapMethod.id,
    'durationToleranceSec': durationToleranceSec,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AdeclipPreset fromJson(Map<String, Object?> json) {
    final id = AdeclipPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = AdeclipPreset(
      id: id,
      windowMs: requireJsonFiniteArg(json, 'windowMs'),
      overlapPercent: requireJsonFiniteArg(json, 'overlapPercent'),
      arOrderPercent: requireJsonFiniteArg(json, 'arOrderPercent'),
      threshold: requireJsonFiniteArg(json, 'threshold'),
      hsize: requireJsonIntArg(json, 'hsize'),
      overlapMethod: AdeclipOverlapMethod.fromId(
        requireJsonStringArg(json, 'overlapMethod'),
      ),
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
    return other is AdeclipPreset &&
        other.id == id &&
        other.windowMs == windowMs &&
        other.overlapPercent == overlapPercent &&
        other.arOrderPercent == arOrderPercent &&
        other.threshold == threshold &&
        other.hsize == hsize &&
        other.overlapMethod == overlapMethod &&
        other.durationToleranceSec == durationToleranceSec;
  }

  @override
  int get hashCode => Object.hash(
    id,
    windowMs,
    overlapPercent,
    arOrderPercent,
    threshold,
    hsize,
    overlapMethod,
    durationToleranceSec,
  );
}
