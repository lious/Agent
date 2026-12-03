/// Jump-cut configuration, parameter guardrails, and built-in presets.
/// Web-safe: no dart:io.
library;

import 'jump_cut_json.dart';

/// Built-in silence / breath jump-cut starting points.
///
/// Identifiers are stable snake_case strings matching the Increment
/// 18.01 brief.
enum SilenceJumpCutPreset {
  /// Tight, fast-paced podcast edit that trims short pauses.
  podcastTight('podcast_tight', '播客紧凑', 'Podcast Tight'),

  /// YouTube talking-head / monologue pacing.
  youtubeTalkingHead(
    'youtube_talking_head',
    'YouTube 口播',
    'YouTube Talking Head',
  ),

  /// Interview edit that keeps natural breathing room.
  interviewNatural('interview_natural', '访谈自然呼吸', 'Interview Natural');

  const SilenceJumpCutPreset(this.id, this.nameZh, this.nameEn);

  /// Stable wire name, e.g. `podcast_tight`.
  final String id;

  /// Short Chinese display name.
  final String nameZh;

  /// Short English display name.
  final String nameEn;

  static const List<SilenceJumpCutPreset> catalog = <SilenceJumpCutPreset>[
    SilenceJumpCutPreset.podcastTight,
    SilenceJumpCutPreset.youtubeTalkingHead,
    SilenceJumpCutPreset.interviewNatural,
  ];

  static SilenceJumpCutPreset fromId(String id) {
    for (final value in SilenceJumpCutPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown silence jump-cut preset');
  }

  static SilenceJumpCutPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }
}

/// Validated parameters that control silence detection, breath padding,
/// anti-click fades, and the minimum kept-segment guardrail.
final class SilenceJumpCutConfig {
  SilenceJumpCutConfig({
    double silenceThresholdDb = defaultSilenceThresholdDb,
    double minSilenceDurationMs = defaultMinSilenceDurationMs,
    double prePadMs = defaultPrePadMs,
    double postPadMs = defaultPostPadMs,
    double audioFadeMs = defaultAudioFadeMs,
    double minRetainedSegmentMs = defaultMinRetainedSegmentMs,
    this.preset,
  }) : silenceThresholdDb = _fieldInRange(
         silenceThresholdDb,
         'silenceThresholdDb',
         silenceThresholdDbMin,
         silenceThresholdDbMax,
       ),
       minSilenceDurationMs = _fieldInRange(
         minSilenceDurationMs,
         'minSilenceDurationMs',
         minSilenceDurationMsMin,
         minSilenceDurationMsMax,
       ),
       prePadMs = _fieldInRange(prePadMs, 'prePadMs', padMsMin, padMsMax),
       postPadMs = _fieldInRange(postPadMs, 'postPadMs', padMsMin, padMsMax),
       audioFadeMs = _fieldInRange(
         audioFadeMs,
         'audioFadeMs',
         audioFadeMsMin,
         audioFadeMsMax,
       ),
       minRetainedSegmentMs = _fieldInRange(
         minRetainedSegmentMs,
         'minRetainedSegmentMs',
         minRetainedSegmentMsMin,
         minRetainedSegmentMsMax,
       );

  /// Build one of the three catalogued editorial presets.
  factory SilenceJumpCutConfig.preset(SilenceJumpCutPreset preset) {
    switch (preset) {
      case SilenceJumpCutPreset.podcastTight:
        return SilenceJumpCutConfig(
          silenceThresholdDb: -35.0,
          minSilenceDurationMs: 200.0,
          prePadMs: 60.0,
          postPadMs: 80.0,
          audioFadeMs: 16.0,
          minRetainedSegmentMs: 100.0,
          preset: preset,
        );
      case SilenceJumpCutPreset.youtubeTalkingHead:
        return SilenceJumpCutConfig(
          silenceThresholdDb: -38.0,
          minSilenceDurationMs: 400.0,
          prePadMs: 100.0,
          postPadMs: 140.0,
          audioFadeMs: 24.0,
          minRetainedSegmentMs: 100.0,
          preset: preset,
        );
      case SilenceJumpCutPreset.interviewNatural:
        return SilenceJumpCutConfig(
          silenceThresholdDb: -42.0,
          minSilenceDurationMs: 800.0,
          prePadMs: 160.0,
          postPadMs: 200.0,
          audioFadeMs: 32.0,
          minRetainedSegmentMs: 100.0,
          preset: preset,
        );
    }
  }

  static const silenceThresholdDbMin = -60.0;
  static const silenceThresholdDbMax = -10.0;
  static const defaultSilenceThresholdDb = -38.0;

  static const minSilenceDurationMsMin = 100.0;
  static const minSilenceDurationMsMax = 10000.0;
  static const defaultMinSilenceDurationMs = 400.0;

  static const padMsMin = 0.0;
  static const padMsMax = 2000.0;
  static const defaultPrePadMs = 100.0;
  static const defaultPostPadMs = 120.0;

  static const audioFadeMsMin = 0.0;
  static const audioFadeMsMax = 200.0;
  static const defaultAudioFadeMs = 20.0;

  static const minRetainedSegmentMsMin = 1.0;
  static const minRetainedSegmentMsMax = 10000.0;
  static const defaultMinRetainedSegmentMs = 100.0;

  static const jsonKeys = <String>[
    'silenceThresholdDb',
    'minSilenceDurationMs',
    'prePadMs',
    'postPadMs',
    'audioFadeMs',
    'minRetainedSegmentMs',
    'preset',
  ];

  /// Silence threshold in dBFS. Samples at or below this RMS (and
  /// peak) level are candidates for removal.
  final double silenceThresholdDb;

  /// Shortest continuous silence, in milliseconds, that may be cut.
  final double minSilenceDurationMs;

  /// Breath room kept before each retained speech onset, in ms.
  final double prePadMs;

  /// Breath room kept after each retained speech offset, in ms.
  final double postPadMs;

  /// Requested audio fade-in / fade-out duration, in ms. The planner
  /// additionally caps each fade at half the retained segment length
  /// so the two fades never overlap past the midpoint.
  final double audioFadeMs;

  /// Retained segments shorter than this (ms) are dropped.
  final double minRetainedSegmentMs;

  /// Catalog preset this config was built from, or `null` for a custom
  /// parameter set.
  final SilenceJumpCutPreset? preset;

  static double _fieldInRange(
    double value,
    String name,
    double min,
    double max,
  ) {
    requireInRange(value, name, min, max);
    return canonicalDouble(value, name);
  }

  Map<String, Object?> toJson() => {
    'silenceThresholdDb': silenceThresholdDb,
    'minSilenceDurationMs': minSilenceDurationMs,
    'prePadMs': prePadMs,
    'postPadMs': postPadMs,
    'audioFadeMs': audioFadeMs,
    'minRetainedSegmentMs': minRetainedSegmentMs,
    'preset': preset?.id,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SilenceJumpCutConfig.fromJson(Map<String, Object?> json) {
    final rawPreset = json['preset'];
    return SilenceJumpCutConfig(
      silenceThresholdDb: requireJsonFinite(json, 'silenceThresholdDb'),
      minSilenceDurationMs: requireJsonFinite(json, 'minSilenceDurationMs'),
      prePadMs: requireJsonFinite(json, 'prePadMs'),
      postPadMs: requireJsonFinite(json, 'postPadMs'),
      audioFadeMs: requireJsonFinite(json, 'audioFadeMs'),
      minRetainedSegmentMs: requireJsonFinite(json, 'minRetainedSegmentMs'),
      preset: rawPreset == null
          ? null
          : SilenceJumpCutPreset.fromJson(rawPreset),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SilenceJumpCutConfig &&
      other.silenceThresholdDb == silenceThresholdDb &&
      other.minSilenceDurationMs == minSilenceDurationMs &&
      other.prePadMs == prePadMs &&
      other.postPadMs == postPadMs &&
      other.audioFadeMs == audioFadeMs &&
      other.minRetainedSegmentMs == minRetainedSegmentMs &&
      other.preset == preset;

  @override
  int get hashCode => Object.hash(
    silenceThresholdDb,
    minSilenceDurationMs,
    prePadMs,
    postPadMs,
    audioFadeMs,
    minRetainedSegmentMs,
    preset,
  );

  @override
  String toString() =>
      'SilenceJumpCutConfig(threshold: $silenceThresholdDb dB, '
      'minSilence: $minSilenceDurationMs ms, prePad: $prePadMs, '
      'postPad: $postPadMs, fade: $audioFadeMs, '
      'minRetain: $minRetainedSegmentMs, preset: ${preset?.id})';
}
