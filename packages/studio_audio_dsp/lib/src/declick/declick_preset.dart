/// Built-in impulse declick presets.
/// Web-safe: no dart:io.
library;

import 'declick_overlap_method.dart';
import 'declick_preset_id.dart';
import 'declick_units.dart';

/// A validated declick style: the FFmpeg 7.1.5 `adeclick` window,
/// overlap, autoregression order, threshold, burst fusion, overlap
/// method, the half-window used to scope or report already-located
/// impulse points, and the duration-error tolerance the E2E
/// pass/fail check uses.
///
/// Documented defaults (units taken from `ffmpeg -h filter=adeclick`
/// on this 7.1.5 binary: `window` in milliseconds, `overlap` /
/// `arorder` / `burst` in percent of the window, `threshold`
/// unitless, `method` is `add` or `save`):
///   * `dialogue_pops` — window 40 ms, overlap 75, arorder 4,
///     threshold 3, burst 2, method `add`, 100 ms scope
///     half-window, 5 ms tolerance. A mid, speech-friendly window
///     slightly shorter than the 55 ms filter default, with a
///     slightly higher threshold so mouth / saliva clicks are
///     caught without being as aggressive as vinyl restoration.
///   * `jump_edit_ticks` — window 10 ms (the filter minimum; a
///     short window for ticks inside a shot, not a cut-point
///     crossfade), overlap 75, arorder 8, threshold 2, burst 1,
///     method `add`, 50 ms scope half-window, 5 ms tolerance.
///   * `vinyl_crackle` — window 25 ms, overlap 85, arorder 10,
///     threshold 1, burst 6, method `add`, 80 ms scope half-window,
///     5 ms tolerance. Shorter window, higher overlap, lower
///     threshold and stronger burst fusion for denser fine crackle.
///   * `report_only` — the 55 / 75 / 2 / 2 / 2 / `add` filter
///     defaults are stored for documentation and inspection only.
///     The planner never emits `adeclick` and never changes PCM.
final class DeclickPreset {
  DeclickPreset({
    required this.id,
    required double windowMs,
    required double overlapPercent,
    required double arOrderPercent,
    required double threshold,
    required double burstPercent,
    required this.overlapMethod,
    required double scopeHalfWindowSec,
    required double durationToleranceSec,
  }) : windowMs = canonicalizeDeclickDouble(windowMs),
       overlapPercent = canonicalizeDeclickDouble(overlapPercent),
       arOrderPercent = canonicalizeDeclickDouble(arOrderPercent),
       threshold = canonicalizeDeclickDouble(threshold),
       burstPercent = canonicalizeDeclickDouble(burstPercent),
       scopeHalfWindowSec = canonicalizeDeclickDouble(scopeHalfWindowSec),
       durationToleranceSec = canonicalizeDeclickDouble(durationToleranceSec) {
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
    'burstPercent',
    'overlapMethod',
    'scopeHalfWindowSec',
    'durationToleranceSec',
    'reportsOnly',
  ];

  final DeclickPresetId id;

  /// FFmpeg 7.1.5 `adeclick` `window`, in milliseconds.
  final double windowMs;

  /// FFmpeg 7.1.5 `adeclick` `overlap`, in percent of [windowMs].
  final double overlapPercent;

  /// FFmpeg 7.1.5 `adeclick` `arorder`, in percent of [windowMs].
  final double arOrderPercent;

  /// FFmpeg 7.1.5 `adeclick` `threshold`.
  final double threshold;

  /// FFmpeg 7.1.5 `adeclick` `burst`, in percent of [windowMs].
  final double burstPercent;

  /// FFmpeg 7.1.5 `adeclick` `method`.
  final DeclickOverlapMethod overlapMethod;

  /// Half-window, in seconds, used to scope `enable` around a
  /// caller-supplied impulse point, or to report an inspection
  /// window. Unused as a filter argument when [reportsOnly] is
  /// true or when no impulse points were provided.
  final double scopeHalfWindowSec;

  /// Inclusive duration-error window used by the planner and E2E,
  /// in seconds. `adeclick` does not change duration.
  final double durationToleranceSec;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit a repair filter.
  bool get reportsOnly => id.reportsOnly;

  /// Dialogue / mouth impulse pops: 40 ms window, threshold 3.
  static final dialoguePops = DeclickPreset(
    id: DeclickPresetId.dialoguePops,
    windowMs: 40,
    overlapPercent: 75,
    arOrderPercent: 4,
    threshold: 3,
    burstPercent: 2,
    overlapMethod: DeclickOverlapMethod.add,
    scopeHalfWindowSec: 0.100,
    durationToleranceSec: 0.005,
  );

  /// In-shot ticks: 10 ms short window, not a cut-point crossfade.
  static final jumpEditTicks = DeclickPreset(
    id: DeclickPresetId.jumpEditTicks,
    windowMs: 10,
    overlapPercent: 75,
    arOrderPercent: 8,
    threshold: 2,
    burstPercent: 1,
    overlapMethod: DeclickOverlapMethod.add,
    scopeHalfWindowSec: 0.050,
    durationToleranceSec: 0.005,
  );

  /// Denser fine crackle: 25 ms window, threshold 1, burst 6.
  static final vinylCrackle = DeclickPreset(
    id: DeclickPresetId.vinylCrackle,
    windowMs: 25,
    overlapPercent: 85,
    arOrderPercent: 10,
    threshold: 1,
    burstPercent: 6,
    overlapMethod: DeclickOverlapMethod.add,
    scopeHalfWindowSec: 0.080,
    durationToleranceSec: 0.005,
  );

  /// Report only: stored filter defaults, no repair, 5 ms tolerance.
  static final reportOnly = DeclickPreset(
    id: DeclickPresetId.reportOnly,
    windowMs: 55,
    overlapPercent: 75,
    arOrderPercent: 2,
    threshold: 2,
    burstPercent: 2,
    overlapMethod: DeclickOverlapMethod.add,
    scopeHalfWindowSec: 0.050,
    durationToleranceSec: 0.005,
  );

  static final List<DeclickPreset> catalog = <DeclickPreset>[
    dialoguePops,
    jumpEditTicks,
    vinylCrackle,
    reportOnly,
  ];

  static DeclickPreset byId(DeclickPresetId id) {
    switch (id) {
      case DeclickPresetId.dialoguePops:
        return dialoguePops;
      case DeclickPresetId.jumpEditTicks:
        return jumpEditTicks;
      case DeclickPresetId.vinylCrackle:
        return vinylCrackle;
      case DeclickPresetId.reportOnly:
        return reportOnly;
    }
  }

  static DeclickPreset fromId(String id) => byId(DeclickPresetId.fromId(id));

  void _validate() {
    requireInRange(
      windowMs,
      'windowMs',
      declickWindowMsMin,
      declickWindowMsMax,
    );
    requireInRange(
      overlapPercent,
      'overlapPercent',
      declickOverlapPercentMin,
      declickOverlapPercentMax,
    );
    requireInRange(
      arOrderPercent,
      'arOrderPercent',
      declickArOrderPercentMin,
      declickArOrderPercentMax,
    );
    requireInRange(
      threshold,
      'threshold',
      declickThresholdMin,
      declickThresholdMax,
    );
    requireInRange(
      burstPercent,
      'burstPercent',
      declickBurstPercentMin,
      declickBurstPercentMax,
    );
    requireInRange(
      scopeHalfWindowSec,
      'scopeHalfWindowSec',
      declickScopeHalfWindowAbsMin,
      declickScopeHalfWindowAbsMax,
    );
    requireInRange(
      durationToleranceSec,
      'durationToleranceSec',
      declickToleranceAbsMin,
      declickToleranceAbsMax,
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
    'burstPercent': burstPercent,
    'overlapMethod': overlapMethod.id,
    'scopeHalfWindowSec': scopeHalfWindowSec,
    'durationToleranceSec': durationToleranceSec,
    'reportsOnly': reportsOnly,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickPreset fromJson(Map<String, Object?> json) {
    final id = DeclickPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final preset = DeclickPreset(
      id: id,
      windowMs: requireJsonFiniteArg(json, 'windowMs'),
      overlapPercent: requireJsonFiniteArg(json, 'overlapPercent'),
      arOrderPercent: requireJsonFiniteArg(json, 'arOrderPercent'),
      threshold: requireJsonFiniteArg(json, 'threshold'),
      burstPercent: requireJsonFiniteArg(json, 'burstPercent'),
      overlapMethod: DeclickOverlapMethod.fromId(
        requireJsonStringArg(json, 'overlapMethod'),
      ),
      scopeHalfWindowSec: requireJsonFiniteArg(json, 'scopeHalfWindowSec'),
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
    return other is DeclickPreset &&
        other.id == id &&
        other.windowMs == windowMs &&
        other.overlapPercent == overlapPercent &&
        other.arOrderPercent == arOrderPercent &&
        other.threshold == threshold &&
        other.burstPercent == burstPercent &&
        other.overlapMethod == overlapMethod &&
        other.scopeHalfWindowSec == scopeHalfWindowSec &&
        other.durationToleranceSec == durationToleranceSec;
  }

  @override
  int get hashCode => Object.hash(
    id,
    windowMs,
    overlapPercent,
    arOrderPercent,
    threshold,
    burstPercent,
    overlapMethod,
    scopeHalfWindowSec,
    durationToleranceSec,
  );
}
