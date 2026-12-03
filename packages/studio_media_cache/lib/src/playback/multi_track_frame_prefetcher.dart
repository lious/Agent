/// Deterministic multi-track lookahead frame prefetcher.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:math' as math;

import '../scheduler/canonical_json.dart';
import 'adaptive_preview_quality.dart';
import 'playback_exceptions.dart';
import 'playback_json.dart';

/// Kind of timeline track considered by the prefetcher.
enum PrefetchTrackKind {
  video,
  overlay,
  title,
  adjustment,
  audio,
  other;

  String get wireName => name;

  /// Default sort weight (higher is preferred) when a spec omits one.
  int get defaultPriorityWeight => switch (this) {
    PrefetchTrackKind.video => 40,
    PrefetchTrackKind.overlay => 30,
    PrefetchTrackKind.title => 20,
    PrefetchTrackKind.adjustment => 15,
    PrefetchTrackKind.audio => 10,
    PrefetchTrackKind.other => 10,
  };

  static PrefetchTrackKind fromWire(String raw) {
    for (final value in PrefetchTrackKind.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown PrefetchTrackKind: $raw',
    );
  }
}

/// Stable plan reason codes. Wire form is the screaming-snake name.
enum PrefetchPlanReason {
  ok('OK', '预取计划已生成', 'Prefetch plan generated'),
  emptyTracks('EMPTY_TRACKS', '没有可预取的轨道', 'No tracks were supplied'),
  zeroBudget('ZERO_BUDGET', '可用内存预算为零', 'Available memory budget is zero'),
  memoryBudgetExceeded(
    'MEMORY_BUDGET_EXCEEDED',
    '部分候选帧因内存预算不足被裁剪',
    'Some candidate frames were trimmed to fit the memory budget',
  ),
  playheadClamped(
    'PLAYHEAD_CLAMPED',
    '播放头帧号已钳位到非负',
    'Playhead frame was clamped to a non-negative index',
  ),
  pausedWindow(
    'PAUSED_WINDOW',
    '暂停状态下预取播放头附近的小窗口',
    'Paused: prefetching a small window around the playhead',
  ),
  forwardLookahead(
    'FORWARD_LOOKAHEAD',
    '正向前瞻预取窗口',
    'Forward lookahead prefetch window',
  ),
  reverseLookahead(
    'REVERSE_LOOKAHEAD',
    '反向前瞻预取窗口',
    'Reverse lookahead prefetch window',
  ),
  qualityScaled(
    'QUALITY_SCALED',
    '已按当前画质档位缩放每帧字节数',
    'Per-frame bytes were scaled by the current quality rung',
  );

  const PrefetchPlanReason(this.wireName, this.messageZh, this.messageEn);

  final String wireName;
  final String messageZh;
  final String messageEn;

  static PrefetchPlanReason fromWire(String raw) {
    for (final value in PrefetchPlanReason.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown PrefetchPlanReason: $raw',
    );
  }
}

/// Planning knobs for [MultiTrackFramePrefetcher].
final class MultiTrackPrefetchPolicy {
  MultiTrackPrefetchPolicy({
    this.baseLookaheadFrames = 16,
    this.pauseRadiusFrames = 2,
  }) {
    if (baseLookaheadFrames < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'baseLookaheadFrames must be >= 0',
      );
    }
    if (pauseRadiusFrames < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'pauseRadiusFrames must be >= 0',
      );
    }
  }

  static final defaults = MultiTrackPrefetchPolicy();

  /// Lookahead span in frames at 1×. Scaled by max(speed, 1).
  final int baseLookaheadFrames;

  /// Inclusive radius around the playhead used when paused (K / 0×).
  final int pauseRadiusFrames;

  MultiTrackPrefetchPolicy copyWith({
    int? baseLookaheadFrames,
    int? pauseRadiusFrames,
  }) {
    return MultiTrackPrefetchPolicy(
      baseLookaheadFrames: baseLookaheadFrames ?? this.baseLookaheadFrames,
      pauseRadiusFrames: pauseRadiusFrames ?? this.pauseRadiusFrames,
    );
  }

  Map<String, Object?> toJson() => {
    'baseLookaheadFrames': baseLookaheadFrames,
    'pauseRadiusFrames': pauseRadiusFrames,
  };

  factory MultiTrackPrefetchPolicy.fromJson(Object? json) {
    final map = asJsonObject(json, 'MultiTrackPrefetchPolicy');
    return MultiTrackPrefetchPolicy(
      baseLookaheadFrames: requireInt(map, 'baseLookaheadFrames'),
      pauseRadiusFrames: requireInt(map, 'pauseRadiusFrames'),
    );
  }

  String toCanonicalJson() => canonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is MultiTrackPrefetchPolicy &&
      other.baseLookaheadFrames == baseLookaheadFrames &&
      other.pauseRadiusFrames == pauseRadiusFrames;

  @override
  int get hashCode => Object.hash(baseLookaheadFrames, pauseRadiusFrames);
}

/// Description of one track that may contribute prefetch candidates.
final class PrefetchTrackSpec {
  PrefetchTrackSpec({
    required this.trackId,
    this.kind = PrefetchTrackKind.video,
    required this.startFrame,
    required this.endFrame,
    required this.bytesPerFullQualityFrame,
    this.quality = AdaptivePreviewQuality.full,
    this.hasPrerenderCache = false,
    this.hasProxySource = false,
    int? priorityWeight,
  }) : priorityWeight = priorityWeight ?? kind.defaultPriorityWeight {
    if (trackId.isEmpty) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'trackId must not be empty',
      );
    }
    if (endFrame < startFrame) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'endFrame must be >= startFrame',
      );
    }
    if (bytesPerFullQualityFrame < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'bytesPerFullQualityFrame must be >= 0',
      );
    }
  }

  final String trackId;
  final PrefetchTrackKind kind;

  /// Inclusive frame interval covered by this track.
  final int startFrame;
  final int endFrame;

  /// Estimated bytes for one frame at [AdaptivePreviewQuality.full].
  final int bytesPerFullQualityFrame;
  final AdaptivePreviewQuality quality;
  final bool hasPrerenderCache;
  final bool hasProxySource;

  /// Higher values are preferred when distances tie.
  final int priorityWeight;

  /// Ceiling of `bytesPerFullQualityFrame * quality.memoryFactor`.
  int bytesForQuality(AdaptivePreviewQuality quality) {
    final scaled = bytesPerFullQualityFrame * quality.memoryFactor;
    if (scaled <= 0) {
      return 0;
    }
    return scaled.ceil();
  }

  Map<String, Object?> toJson() => {
    'bytesPerFullQualityFrame': bytesPerFullQualityFrame,
    'endFrame': endFrame,
    'hasPrerenderCache': hasPrerenderCache,
    'hasProxySource': hasProxySource,
    'kind': kind.wireName,
    'priorityWeight': priorityWeight,
    'quality': quality.wireName,
    'startFrame': startFrame,
    'trackId': trackId,
  };

  factory PrefetchTrackSpec.fromJson(Object? json) {
    final map = asJsonObject(json, 'PrefetchTrackSpec');
    return PrefetchTrackSpec(
      trackId: requireString(map, 'trackId'),
      kind: PrefetchTrackKind.fromWire(requireString(map, 'kind')),
      startFrame: requireInt(map, 'startFrame'),
      endFrame: requireInt(map, 'endFrame'),
      bytesPerFullQualityFrame: requireInt(map, 'bytesPerFullQualityFrame'),
      quality: AdaptivePreviewQuality.fromWire(requireString(map, 'quality')),
      hasPrerenderCache: requireBool(map, 'hasPrerenderCache'),
      hasProxySource: requireBool(map, 'hasProxySource'),
      priorityWeight: requireInt(map, 'priorityWeight'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PrefetchTrackSpec &&
      other.trackId == trackId &&
      other.kind == kind &&
      other.startFrame == startFrame &&
      other.endFrame == endFrame &&
      other.bytesPerFullQualityFrame == bytesPerFullQualityFrame &&
      other.quality == quality &&
      other.hasPrerenderCache == hasPrerenderCache &&
      other.hasProxySource == hasProxySource &&
      other.priorityWeight == priorityWeight;

  @override
  int get hashCode => Object.hash(
    trackId,
    kind,
    startFrame,
    endFrame,
    bytesPerFullQualityFrame,
    quality,
    hasPrerenderCache,
    hasProxySource,
    priorityWeight,
  );
}

/// One accepted frame in a [MultiTrackPrefetchPlan].
final class PrefetchPlanEntry {
  PrefetchPlanEntry({
    required this.trackId,
    required this.kind,
    required this.frameIndex,
    required this.bytes,
    required this.distanceFrames,
    required this.priorityWeight,
    required this.quality,
    required this.hasPrerenderCache,
    required this.hasProxySource,
  }) {
    if (trackId.isEmpty) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'trackId must not be empty',
      );
    }
    if (bytes < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'bytes must be >= 0',
      );
    }
    if (distanceFrames < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'distanceFrames must be >= 0',
      );
    }
  }

  final String trackId;
  final PrefetchTrackKind kind;
  final int frameIndex;
  final int bytes;
  final int distanceFrames;
  final int priorityWeight;
  final AdaptivePreviewQuality quality;
  final bool hasPrerenderCache;
  final bool hasProxySource;

  /// Dedup key: same track and same frame.
  String get fingerprint => '$trackId:$frameIndex';

  Map<String, Object?> toJson() => {
    'bytes': bytes,
    'distanceFrames': distanceFrames,
    'frameIndex': frameIndex,
    'hasPrerenderCache': hasPrerenderCache,
    'hasProxySource': hasProxySource,
    'kind': kind.wireName,
    'priorityWeight': priorityWeight,
    'quality': quality.wireName,
    'trackId': trackId,
  };

  factory PrefetchPlanEntry.fromJson(Object? json) {
    final map = asJsonObject(json, 'PrefetchPlanEntry');
    return PrefetchPlanEntry(
      trackId: requireString(map, 'trackId'),
      kind: PrefetchTrackKind.fromWire(requireString(map, 'kind')),
      frameIndex: requireInt(map, 'frameIndex'),
      bytes: requireInt(map, 'bytes'),
      distanceFrames: requireInt(map, 'distanceFrames'),
      priorityWeight: requireInt(map, 'priorityWeight'),
      quality: AdaptivePreviewQuality.fromWire(requireString(map, 'quality')),
      hasPrerenderCache: requireBool(map, 'hasPrerenderCache'),
      hasProxySource: requireBool(map, 'hasProxySource'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PrefetchPlanEntry &&
      other.trackId == trackId &&
      other.kind == kind &&
      other.frameIndex == frameIndex &&
      other.bytes == bytes &&
      other.distanceFrames == distanceFrames &&
      other.priorityWeight == priorityWeight &&
      other.quality == quality &&
      other.hasPrerenderCache == hasPrerenderCache &&
      other.hasProxySource == hasProxySource;

  @override
  int get hashCode => Object.hash(
    trackId,
    kind,
    frameIndex,
    bytes,
    distanceFrames,
    priorityWeight,
    quality,
    hasPrerenderCache,
    hasProxySource,
  );
}

/// Immutable prefetch plan produced by [MultiTrackFramePrefetcher.plan].
final class MultiTrackPrefetchPlan {
  MultiTrackPrefetchPlan({
    required this.requestedPlayheadFrame,
    required this.playheadFrame,
    required this.direction,
    required this.playbackRate,
    required this.step,
    required this.lookaheadSpan,
    required this.memoryBudgetBytes,
    required this.reservedBytes,
    required this.availableBudgetBytes,
    required this.quality,
    required this.policy,
    required List<PrefetchPlanEntry> entries,
    required this.acceptedBytes,
    required this.trimmedCount,
    required this.trimmedBytes,
    required List<PrefetchPlanReason> reasons,
  }) : entries = unmodifiableList(entries),
       reasons = unmodifiableList(reasons) {
    if (availableBudgetBytes < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'availableBudgetBytes must be >= 0',
      );
    }
    if (acceptedBytes < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'acceptedBytes must be >= 0',
      );
    }
    if (acceptedBytes > availableBudgetBytes) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'acceptedBytes must be <= availableBudgetBytes',
      );
    }
    if (trimmedCount < 0 || trimmedBytes < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'trimmedCount and trimmedBytes must be >= 0',
      );
    }
    if (direction != -1 && direction != 0 && direction != 1) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'direction must be -1, 0 or 1',
      );
    }
  }

  /// Playhead supplied by the caller, before clamping.
  final int requestedPlayheadFrame;

  /// Effective playhead used for planning (`max(0, requestedPlayheadFrame)`).
  final int playheadFrame;

  /// `+1` forward, `-1` reverse, `0` paused.
  final int direction;
  final double playbackRate;

  /// Frame stride used to sample the lookahead window.
  final int step;

  /// Maximum absolute distance from the playhead considered, in frames.
  final int lookaheadSpan;
  final int memoryBudgetBytes;
  final int reservedBytes;
  final int availableBudgetBytes;

  /// Quality used to scale per-frame bytes (override or per-track).
  /// `null` means each track used its own quality.
  final AdaptivePreviewQuality? quality;
  final MultiTrackPrefetchPolicy policy;
  final List<PrefetchPlanEntry> entries;
  final int acceptedBytes;
  final int trimmedCount;
  final int trimmedBytes;
  final List<PrefetchPlanReason> reasons;

  List<String> get reasonCodes => [
    for (final reason in reasons) reason.wireName,
  ];

  String get summary => reasons.map((reason) => reason.messageEn).join('; ');

  Map<String, Object?> toJson() => {
    'acceptedBytes': acceptedBytes,
    'availableBudgetBytes': availableBudgetBytes,
    'direction': direction,
    'entries': [for (final entry in entries) entry.toJson()],
    'lookaheadSpan': lookaheadSpan,
    'memoryBudgetBytes': memoryBudgetBytes,
    'playheadFrame': playheadFrame,
    'playbackRate': playbackRate,
    'policy': policy.toJson(),
    'quality': quality?.wireName,
    'requestedPlayheadFrame': requestedPlayheadFrame,
    'reservedBytes': reservedBytes,
    'schema': MultiTrackFramePrefetcher.schemaId,
    'step': step,
    'reasons': [for (final reason in reasons) reason.wireName],
    'trimmedBytes': trimmedBytes,
    'trimmedCount': trimmedCount,
  };

  factory MultiTrackPrefetchPlan.fromJson(Object? json) {
    final map = asJsonObject(json, 'MultiTrackPrefetchPlan');
    final qualityRaw = map['quality'];
    return MultiTrackPrefetchPlan(
      requestedPlayheadFrame: requireInt(map, 'requestedPlayheadFrame'),
      playheadFrame: requireInt(map, 'playheadFrame'),
      direction: requireInt(map, 'direction'),
      playbackRate: requireDouble(map, 'playbackRate'),
      step: requireInt(map, 'step'),
      lookaheadSpan: requireInt(map, 'lookaheadSpan'),
      memoryBudgetBytes: requireInt(map, 'memoryBudgetBytes'),
      reservedBytes: requireInt(map, 'reservedBytes'),
      availableBudgetBytes: requireInt(map, 'availableBudgetBytes'),
      quality: qualityRaw == null
          ? null
          : AdaptivePreviewQuality.fromWire('$qualityRaw'),
      policy: MultiTrackPrefetchPolicy.fromJson(requirePresent(map, 'policy')),
      entries: [
        for (final item in requireList(map, 'entries'))
          PrefetchPlanEntry.fromJson(item),
      ],
      acceptedBytes: requireInt(map, 'acceptedBytes'),
      trimmedCount: requireInt(map, 'trimmedCount'),
      trimmedBytes: requireInt(map, 'trimmedBytes'),
      reasons: [
        for (final item in requireList(map, 'reasons'))
          PrefetchPlanReason.fromWire('$item'),
      ],
    );
  }

  String toCanonicalJson() => canonicalJson(toJson());

  factory MultiTrackPrefetchPlan.fromCanonicalJson(String source) {
    Object? decoded;
    try {
      decoded = decodeJsonValue(source);
    } on FormatException catch (error) {
      throw PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidJson,
        error.message,
      );
    }
    return MultiTrackPrefetchPlan.fromJson(decoded);
  }

  @override
  bool operator ==(Object other) =>
      other is MultiTrackPrefetchPlan &&
      other.requestedPlayheadFrame == requestedPlayheadFrame &&
      other.playheadFrame == playheadFrame &&
      other.direction == direction &&
      other.playbackRate == playbackRate &&
      other.step == step &&
      other.lookaheadSpan == lookaheadSpan &&
      other.memoryBudgetBytes == memoryBudgetBytes &&
      other.reservedBytes == reservedBytes &&
      other.availableBudgetBytes == availableBudgetBytes &&
      other.quality == quality &&
      other.policy == policy &&
      listEquals(other.entries, entries) &&
      other.acceptedBytes == acceptedBytes &&
      other.trimmedCount == trimmedCount &&
      other.trimmedBytes == trimmedBytes &&
      listEquals(other.reasons, reasons);

  @override
  int get hashCode => Object.hash(
    requestedPlayheadFrame,
    playheadFrame,
    direction,
    playbackRate,
    step,
    lookaheadSpan,
    memoryBudgetBytes,
    reservedBytes,
    availableBudgetBytes,
    quality,
    policy,
    Object.hashAll(entries),
    acceptedBytes,
    trimmedCount,
    trimmedBytes,
    Object.hashAll(reasons),
  );
}

/// Builds a deterministic lookahead prefetch window and trims it to budget.
final class MultiTrackFramePrefetcher {
  MultiTrackFramePrefetcher({MultiTrackPrefetchPolicy? policy})
    : policy = policy ?? MultiTrackPrefetchPolicy.defaults;

  static const schemaId = 'multi-track-prefetch-plan-v1';

  final MultiTrackPrefetchPolicy policy;

  /// Plan a prefetch window for the given playhead, rate and tracks.
  ///
  /// [playbackRate] is the signed J-K-L speed. [direction] may override the
  /// sign (`+1` / `-1` / `0`); when omitted it is derived from the rate.
  /// Negative [playheadFrame] values are clamped to `0`.
  MultiTrackPrefetchPlan plan({
    required int playheadFrame,
    required double playbackRate,
    int? direction,
    required List<PrefetchTrackSpec> tracks,
    required int memoryBudgetBytes,
    int reservedBytes = 0,
    AdaptivePreviewQuality? qualityOverride,
    MultiTrackPrefetchPolicy? policy,
  }) {
    requireFinite(playbackRate, 'playbackRate');
    if (memoryBudgetBytes < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'memoryBudgetBytes must be >= 0',
      );
    }
    if (reservedBytes < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'reservedBytes must be >= 0',
      );
    }

    final resolvedPolicy = policy ?? this.policy;
    final resolvedDirection = _resolveDirection(direction, playbackRate);
    final speed = playbackRate.abs();
    final paused = resolvedDirection == 0 || speed == 0.0;
    final effectivePlayhead = playheadFrame < 0 ? 0 : playheadFrame;
    final step = paused ? 1 : math.max(1, speed.round());
    final span = paused
        ? resolvedPolicy.pauseRadiusFrames
        : (resolvedPolicy.baseLookaheadFrames * math.max(speed, 1.0)).round();
    final available = memoryBudgetBytes <= reservedBytes
        ? 0
        : memoryBudgetBytes - reservedBytes;

    final reasons = <PrefetchPlanReason>[];
    if (playheadFrame < 0) {
      reasons.add(PrefetchPlanReason.playheadClamped);
    }
    if (tracks.isEmpty) {
      reasons.add(PrefetchPlanReason.emptyTracks);
    }
    if (available == 0) {
      reasons.add(PrefetchPlanReason.zeroBudget);
    }
    if (paused) {
      reasons.add(PrefetchPlanReason.pausedWindow);
    } else if (resolvedDirection < 0) {
      reasons.add(PrefetchPlanReason.reverseLookahead);
    } else {
      reasons.add(PrefetchPlanReason.forwardLookahead);
    }
    final usesScaledQuality = qualityOverride != null
        ? qualityOverride != AdaptivePreviewQuality.full
        : tracks.any((track) => track.quality != AdaptivePreviewQuality.full);
    if (usesScaledQuality) {
      reasons.add(PrefetchPlanReason.qualityScaled);
    }

    final window = _windowFrames(
      playhead: effectivePlayhead,
      direction: paused ? 0 : resolvedDirection,
      step: step,
      span: span,
    );

    final candidates = <PrefetchPlanEntry>[];
    final seen = <String>{};
    for (final track in tracks) {
      final quality = qualityOverride ?? track.quality;
      final bytes = track.bytesForQuality(quality);
      for (final frame in window) {
        if (frame < track.startFrame || frame > track.endFrame) {
          continue;
        }
        final entry = PrefetchPlanEntry(
          trackId: track.trackId,
          kind: track.kind,
          frameIndex: frame,
          bytes: bytes,
          distanceFrames: (frame - effectivePlayhead).abs(),
          priorityWeight: track.priorityWeight,
          quality: quality,
          hasPrerenderCache: track.hasPrerenderCache,
          hasProxySource: track.hasProxySource,
        );
        if (!seen.add(entry.fingerprint)) {
          continue;
        }
        candidates.add(entry);
      }
    }

    candidates.sort(_compareCandidates);

    final accepted = <PrefetchPlanEntry>[];
    var acceptedBytes = 0;
    var trimmedCount = 0;
    var trimmedBytes = 0;
    for (final candidate in candidates) {
      if (acceptedBytes + candidate.bytes <= available) {
        accepted.add(candidate);
        acceptedBytes += candidate.bytes;
      } else {
        trimmedCount += 1;
        trimmedBytes += candidate.bytes;
      }
    }
    if (trimmedCount > 0) {
      reasons.add(PrefetchPlanReason.memoryBudgetExceeded);
    }
    if (reasons.isEmpty) {
      reasons.add(PrefetchPlanReason.ok);
    }
    reasons.sort((a, b) => a.index.compareTo(b.index));

    return MultiTrackPrefetchPlan(
      requestedPlayheadFrame: playheadFrame,
      playheadFrame: effectivePlayhead,
      direction: paused ? 0 : resolvedDirection,
      playbackRate: playbackRate,
      step: step,
      lookaheadSpan: span,
      memoryBudgetBytes: memoryBudgetBytes,
      reservedBytes: reservedBytes,
      availableBudgetBytes: available,
      quality: qualityOverride,
      policy: resolvedPolicy,
      entries: accepted,
      acceptedBytes: acceptedBytes,
      trimmedCount: trimmedCount,
      trimmedBytes: trimmedBytes,
      reasons: reasons,
    );
  }

  static int _resolveDirection(int? direction, double rate) {
    if (direction != null) {
      if (direction != -1 && direction != 0 && direction != 1) {
        throw PlaybackBudgetException(
          PlaybackBudgetErrorCode.invalidField,
          'direction must be -1, 0 or 1, got $direction',
        );
      }
      return direction;
    }
    if (rate > 0) {
      return 1;
    }
    if (rate < 0) {
      return -1;
    }
    return 0;
  }

  static List<int> _windowFrames({
    required int playhead,
    required int direction,
    required int step,
    required int span,
  }) {
    if (direction == 0) {
      final start = playhead - span < 0 ? 0 : playhead - span;
      return [for (var frame = start; frame <= playhead + span; frame++) frame];
    }
    final frames = <int>[];
    for (var offset = 0; offset <= span; offset += step) {
      final frame = playhead + direction * offset;
      if (frame >= 0) {
        frames.add(frame);
      }
    }
    return frames;
  }

  /// Distance, then higher track priority, then lower frame index, then id.
  static int _compareCandidates(PrefetchPlanEntry a, PrefetchPlanEntry b) {
    final byDistance = a.distanceFrames.compareTo(b.distanceFrames);
    if (byDistance != 0) {
      return byDistance;
    }
    final byPriority = b.priorityWeight.compareTo(a.priorityWeight);
    if (byPriority != 0) {
      return byPriority;
    }
    final byFrame = a.frameIndex.compareTo(b.frameIndex);
    if (byFrame != 0) {
      return byFrame;
    }
    return a.trackId.compareTo(b.trackId);
  }
}
