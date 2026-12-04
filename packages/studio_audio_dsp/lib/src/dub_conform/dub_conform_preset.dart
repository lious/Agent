/// Built-in dub / VO timing-conform presets.
/// Web-safe: no dart:io.
library;

import 'dub_conform_preset_id.dart';
import 'dub_conform_units.dart';

/// A validated rate window: inclusive min/max tempo, whether to
/// prefer end-of-sentence / cue landings, the duration-error
/// tolerance the E2E pass/fail check uses, and the maximum portable
/// `atempo` chain length.
///
/// Documented defaults (tempo is a unitless FFmpeg `atempo` factor;
/// >1 shortens the VO, <1 lengthens it):
///   * `interview_vo` — 0.80..1.25, 50 ms tolerance. Interview
///     voice-over over B-roll; wider than drama so a slightly long
///     answer can still fit a picture window, still speech-natural.
///   * `documentary_narration` — 0.85..1.20, 40 ms tolerance.
///     Composed narration that should hit picture beats; slightly
///     tighter than interview, still wider than lip-sync.
///   * `drama_lip_sync_safe` — 0.92..1.08, 20 ms tolerance. Narrow
///     window so dubbed dialogue stays near on-screen mouth
///     movement (about ±8%).
///   * `podcast_insert` — 0.75..1.35, 80 ms tolerance. Widest
///     speech-natural window; no lip-sync, fitting a host insert
///     into a fixed slot.
///
/// All four presets set [preferLandingPoints] so segmented cues
/// keep later landing points instead of applying one global rate
/// that would drift the last cue end. [maxChainLength] is 8 for
/// every catalogued preset (covers the absolute 0.05..64 override
/// range as a product of 0.5..2.0 stages).
final class DubConformPreset {
  DubConformPreset({
    required this.id,
    required this.preferLandingPoints,
    required double minRate,
    required double maxRate,
    required double durationToleranceSec,
    required this.maxChainLength,
  }) : minRate = canonicalizeDubConformDouble(minRate),
       maxRate = canonicalizeDubConformDouble(maxRate),
       durationToleranceSec = canonicalizeDubConformDouble(
         durationToleranceSec,
       ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'minRate',
    'maxRate',
    'preferLandingPoints',
    'durationToleranceSec',
    'maxChainLength',
  ];

  final DubConformPresetId id;

  /// Inclusive minimum legal tempo factor.
  final double minRate;

  /// Inclusive maximum legal tempo factor.
  final double maxRate;

  /// When true, segmented cues are retimed independently so later
  /// cue ends stay on (or as close as the rate window allows to)
  /// their target ends.
  final bool preferLandingPoints;

  /// Inclusive duration-error window used by the planner and E2E,
  /// in seconds.
  final double durationToleranceSec;

  /// Maximum number of `atempo` stages in one compiled chain.
  final int maxChainLength;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// Interview voice-over over B-roll: 0.80..1.25, 50 ms.
  static final interviewVo = DubConformPreset(
    id: DubConformPresetId.interviewVo,
    minRate: 0.80,
    maxRate: 1.25,
    preferLandingPoints: true,
    durationToleranceSec: 0.050,
    maxChainLength: dubConformDefaultMaxChainLength,
  );

  /// Documentary narration hitting picture beats: 0.85..1.20, 40 ms.
  static final documentaryNarration = DubConformPreset(
    id: DubConformPresetId.documentaryNarration,
    minRate: 0.85,
    maxRate: 1.20,
    preferLandingPoints: true,
    durationToleranceSec: 0.040,
    maxChainLength: dubConformDefaultMaxChainLength,
  );

  /// Drama lip-sync safe window: 0.92..1.08, 20 ms.
  static final dramaLipSyncSafe = DubConformPreset(
    id: DubConformPresetId.dramaLipSyncSafe,
    minRate: 0.92,
    maxRate: 1.08,
    preferLandingPoints: true,
    durationToleranceSec: 0.020,
    maxChainLength: dubConformDefaultMaxChainLength,
  );

  /// Podcast host insert into a fixed slot: 0.75..1.35, 80 ms.
  static final podcastInsert = DubConformPreset(
    id: DubConformPresetId.podcastInsert,
    minRate: 0.75,
    maxRate: 1.35,
    preferLandingPoints: true,
    durationToleranceSec: 0.080,
    maxChainLength: dubConformDefaultMaxChainLength,
  );

  static final List<DubConformPreset> catalog = <DubConformPreset>[
    interviewVo,
    documentaryNarration,
    dramaLipSyncSafe,
    podcastInsert,
  ];

  static DubConformPreset byId(DubConformPresetId id) {
    switch (id) {
      case DubConformPresetId.interviewVo:
        return interviewVo;
      case DubConformPresetId.documentaryNarration:
        return documentaryNarration;
      case DubConformPresetId.dramaLipSyncSafe:
        return dramaLipSyncSafe;
      case DubConformPresetId.podcastInsert:
        return podcastInsert;
    }
  }

  static DubConformPreset fromId(String id) =>
      byId(DubConformPresetId.fromId(id));

  void _validate() {
    requireInRange(
      minRate,
      'minRate',
      dubConformRateAbsMin,
      dubConformRateAbsMax,
    );
    requireInRange(
      maxRate,
      'maxRate',
      dubConformRateAbsMin,
      dubConformRateAbsMax,
    );
    if (minRate - maxRate > dubConformEpsilon) {
      throw ArgumentError.value(minRate, 'minRate', 'must be <= maxRate');
    }
    requireInRange(
      durationToleranceSec,
      'durationToleranceSec',
      dubConformToleranceAbsMin,
      dubConformToleranceAbsMax,
    );
    if (maxChainLength < dubConformChainLengthMin ||
        maxChainLength > dubConformChainLengthMax) {
      throw ArgumentError.value(
        maxChainLength,
        'maxChainLength',
        'must be in $dubConformChainLengthMin..$dubConformChainLengthMax',
      );
    }
  }

  /// Clamp [rate] into this preset's inclusive window.
  double clampRate(double rate) {
    requireFinite(rate, 'rate');
    return canonicalizeDubConformDouble(clampDoubleTo(rate, minRate, maxRate));
  }

  bool rateInRange(double rate) {
    requireFinite(rate, 'rate');
    return rate + dubConformEpsilon >= minRate &&
        rate - dubConformEpsilon <= maxRate;
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'minRate': minRate,
    'maxRate': maxRate,
    'preferLandingPoints': preferLandingPoints,
    'durationToleranceSec': durationToleranceSec,
    'maxChainLength': maxChainLength,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformPreset fromJson(Map<String, Object?> json) {
    final id = DubConformPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    return DubConformPreset(
      id: id,
      minRate: requireJsonFiniteArg(json, 'minRate'),
      maxRate: requireJsonFiniteArg(json, 'maxRate'),
      preferLandingPoints: requireJsonBoolArg(json, 'preferLandingPoints'),
      durationToleranceSec: requireJsonFiniteArg(json, 'durationToleranceSec'),
      maxChainLength: requireJsonIntArg(json, 'maxChainLength'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DubConformPreset &&
        other.id == id &&
        other.minRate == minRate &&
        other.maxRate == maxRate &&
        other.preferLandingPoints == preferLandingPoints &&
        other.durationToleranceSec == durationToleranceSec &&
        other.maxChainLength == maxChainLength;
  }

  @override
  int get hashCode => Object.hash(
    id,
    minRate,
    maxRate,
    preferLandingPoints,
    durationToleranceSec,
    maxChainLength,
  );
}
