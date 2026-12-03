/// Frame-budget engine: EWMA, hysteresis quality shifts and source selection.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:math' as math;

import '../scheduler/canonical_json.dart';
import 'adaptive_preview_quality.dart';
import 'playback_exceptions.dart';
import 'playback_json.dart';

/// Supported real-time playback cadences.
enum PlaybackTargetFps {
  fps24(24),
  fps25(25),
  fps30(30),
  fps60(60);

  const PlaybackTargetFps(this.framesPerSecond);

  /// Integer frames per second (24, 25, 30 or 60).
  final int framesPerSecond;

  /// Single-frame budget in milliseconds: `1000.0 / framesPerSecond`.
  double get frameBudgetMs => 1000.0 / framesPerSecond;

  /// Canonical wire token is the integer cadence itself (`24`, `30`, …).
  String get wireName => '$framesPerSecond';

  static PlaybackTargetFps fromFramesPerSecond(int fps) {
    for (final value in PlaybackTargetFps.values) {
      if (value.framesPerSecond == fps) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unsupported target FPS: $fps (expected 24, 25, 30 or 60)',
    );
  }

  static PlaybackTargetFps fromWire(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('fps') || trimmed.startsWith('FPS')) {
      final rest = trimmed.substring(3);
      final parsed = int.tryParse(rest);
      if (parsed != null) {
        return fromFramesPerSecond(parsed);
      }
    }
    final parsed = int.tryParse(trimmed);
    if (parsed != null) {
      return fromFramesPerSecond(parsed);
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown PlaybackTargetFps: $raw',
    );
  }
}

/// Preferred decode / composite source for the next displayed frame.
enum PlaybackFrameSourcePreference {
  prerenderCache,
  proxyMedia,
  originalMedia;

  String get wireName => name;

  static PlaybackFrameSourcePreference fromWire(String raw) {
    for (final value in PlaybackFrameSourcePreference.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown PlaybackFrameSourcePreference: $raw',
    );
  }
}

/// Concrete action recommended for the current frame.
enum PlaybackFrameAction {
  render,
  usePrerender,
  useProxy,
  skipFrame;

  String get wireName => name;

  static PlaybackFrameAction fromWire(String raw) {
    for (final value in PlaybackFrameAction.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown PlaybackFrameAction: $raw',
    );
  }
}

/// Stable decision reason codes. Wire form is the screaming-snake name.
enum PlaybackDecisionReason {
  withinBudget('WITHIN_BUDGET', '帧耗时处于预算内', 'Frame time is within the budget'),
  ewmaOverBudget(
    'EWMA_OVER_BUDGET',
    'EWMA 帧耗时超过降档阈值',
    'EWMA frame time exceeds the downgrade threshold',
  ),
  consecutiveDrops(
    'CONSECUTIVE_DROPS',
    '连续掉帧达到降档阈值',
    'Consecutive dropped frames reached the downgrade threshold',
  ),
  overlayPressure(
    'OVERLAY_PRESSURE',
    '活跃叠加轨数超过压力阈值',
    'Active overlay track count exceeds the pressure threshold',
  ),
  qualityDowngraded(
    'QUALITY_DOWNGRADED',
    '已自动降低一档预览分辨率',
    'Preview quality was stepped down one rung',
  ),
  qualityUpgraded(
    'QUALITY_UPGRADED',
    '已在迟滞后回升一档预览分辨率',
    'Preview quality was stepped up one rung after hysteresis',
  ),
  hysteresisHold(
    'HYSTERESIS_HOLD',
    '帧耗时尚未低于回升阈值，保持当前档位',
    'Frame time is not yet below the upgrade threshold; quality is held',
  ),
  cooldownHold(
    'COOLDOWN_HOLD',
    '仍在降档冷却窗口内，暂不回升',
    'Still inside the post-change cooldown window; upgrade is held',
  ),
  awaitingStableFrames(
    'AWAITING_STABLE_FRAMES',
    '连续稳定帧数尚未达到回升要求',
    'Not enough consecutive stable frames to upgrade',
  ),
  atDraftFloor(
    'AT_DRAFT_FLOOR',
    '已处于草稿档，无法继续降档',
    'Already at the draft floor; quality cannot drop further',
  ),
  atFullCeiling(
    'AT_FULL_CEILING',
    '已处于全分辨率档',
    'Already at full preview quality',
  ),
  preferPrerender(
    'PREFER_PRERENDER',
    '优先读取预渲染缓存',
    'Prefer the pre-rendered cache',
  ),
  preferProxy('PREFER_PROXY', '优先读取代理素材', 'Prefer the proxy media source'),
  preferOriginal('PREFER_ORIGINAL', '读取原始素材', 'Read the original media source'),
  skipToRecover(
    'SKIP_TO_RECOVER',
    '建议跳帧以追上播放头',
    'Recommend skipping frames to catch up with the playhead',
  );

  const PlaybackDecisionReason(this.wireName, this.messageZh, this.messageEn);

  /// Stable machine code such as `EWMA_OVER_BUDGET`.
  final String wireName;
  final String messageZh;
  final String messageEn;

  static PlaybackDecisionReason fromWire(String raw) {
    for (final value in PlaybackDecisionReason.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      'Unknown PlaybackDecisionReason: $raw',
    );
  }
}

/// Immutable configuration for the frame-budget engine.
final class PlaybackFrameBudgetPolicy {
  PlaybackFrameBudgetPolicy({
    this.targetFps = PlaybackTargetFps.fps30,
    this.ewmaAlpha = 0.3,
    this.downgradeBudgetRatio = 0.90,
    this.downgradeConsecutiveDrops = 3,
    this.overlayPressureThreshold = 4,
    this.overlayPressureBudgetScale = 0.85,
    this.upgradeBudgetRatio = 0.60,
    this.upgradeStableFrames = 15,
    this.upgradeCooldownFrames = 20,
    this.skipBudgetRatio = 1.25,
  }) {
    requireFinite(ewmaAlpha, 'ewmaAlpha');
    if (ewmaAlpha <= 0.0 || ewmaAlpha > 1.0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'ewmaAlpha must be in the interval (0, 1]',
      );
    }
    requireFinite(downgradeBudgetRatio, 'downgradeBudgetRatio');
    if (downgradeBudgetRatio <= 0.0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'downgradeBudgetRatio must be > 0',
      );
    }
    requireFinite(upgradeBudgetRatio, 'upgradeBudgetRatio');
    if (upgradeBudgetRatio <= 0.0 ||
        upgradeBudgetRatio >= downgradeBudgetRatio) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'upgradeBudgetRatio must be > 0 and strictly less than downgradeBudgetRatio',
      );
    }
    if (downgradeConsecutiveDrops < 1) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'downgradeConsecutiveDrops must be >= 1',
      );
    }
    if (overlayPressureThreshold < 1) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'overlayPressureThreshold must be >= 1',
      );
    }
    requireFinite(overlayPressureBudgetScale, 'overlayPressureBudgetScale');
    if (overlayPressureBudgetScale <= 0.0 || overlayPressureBudgetScale > 1.0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'overlayPressureBudgetScale must be in the interval (0, 1]',
      );
    }
    if (upgradeStableFrames < 1) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'upgradeStableFrames must be >= 1',
      );
    }
    if (upgradeCooldownFrames < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'upgradeCooldownFrames must be >= 0',
      );
    }
    requireFinite(skipBudgetRatio, 'skipBudgetRatio');
    if (skipBudgetRatio < downgradeBudgetRatio) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'skipBudgetRatio must be >= downgradeBudgetRatio',
      );
    }
  }

  /// Default policy used when the caller does not supply one.
  static final defaults = PlaybackFrameBudgetPolicy();

  final PlaybackTargetFps targetFps;

  /// EWMA smoothing coefficient in `(0, 1]`.
  final double ewmaAlpha;

  /// Downgrade when EWMA exceeds `frameBudgetMs * downgradeBudgetRatio`.
  final double downgradeBudgetRatio;

  /// Downgrade when this many consecutive frames are classified as drops.
  final int downgradeConsecutiveDrops;

  /// Overlay-track count at which the downgrade budget is tightened.
  final int overlayPressureThreshold;

  /// Multiplier applied to [downgradeBudgetRatio] under overlay pressure.
  final double overlayPressureBudgetScale;

  /// Upgrade only when EWMA is strictly below `frameBudgetMs *` this ratio.
  final double upgradeBudgetRatio;

  /// Consecutive stable (non-dropped) frames required to upgrade.
  final int upgradeStableFrames;

  /// Frames that must elapse after a quality change before an upgrade.
  final int upgradeCooldownFrames;

  /// Recommend a skip when EWMA is at least `frameBudgetMs *` this ratio.
  final double skipBudgetRatio;

  /// `1000.0 / targetFps.framesPerSecond`.
  double get frameBudgetMs => targetFps.frameBudgetMs;

  PlaybackFrameBudgetPolicy copyWith({
    PlaybackTargetFps? targetFps,
    double? ewmaAlpha,
    double? downgradeBudgetRatio,
    int? downgradeConsecutiveDrops,
    int? overlayPressureThreshold,
    double? overlayPressureBudgetScale,
    double? upgradeBudgetRatio,
    int? upgradeStableFrames,
    int? upgradeCooldownFrames,
    double? skipBudgetRatio,
  }) {
    return PlaybackFrameBudgetPolicy(
      targetFps: targetFps ?? this.targetFps,
      ewmaAlpha: ewmaAlpha ?? this.ewmaAlpha,
      downgradeBudgetRatio: downgradeBudgetRatio ?? this.downgradeBudgetRatio,
      downgradeConsecutiveDrops:
          downgradeConsecutiveDrops ?? this.downgradeConsecutiveDrops,
      overlayPressureThreshold:
          overlayPressureThreshold ?? this.overlayPressureThreshold,
      overlayPressureBudgetScale:
          overlayPressureBudgetScale ?? this.overlayPressureBudgetScale,
      upgradeBudgetRatio: upgradeBudgetRatio ?? this.upgradeBudgetRatio,
      upgradeStableFrames: upgradeStableFrames ?? this.upgradeStableFrames,
      upgradeCooldownFrames:
          upgradeCooldownFrames ?? this.upgradeCooldownFrames,
      skipBudgetRatio: skipBudgetRatio ?? this.skipBudgetRatio,
    );
  }

  Map<String, Object?> toJson() => {
    'downgradeBudgetRatio': downgradeBudgetRatio,
    'downgradeConsecutiveDrops': downgradeConsecutiveDrops,
    'ewmaAlpha': ewmaAlpha,
    'overlayPressureBudgetScale': overlayPressureBudgetScale,
    'overlayPressureThreshold': overlayPressureThreshold,
    'skipBudgetRatio': skipBudgetRatio,
    'targetFps': targetFps.wireName,
    'upgradeBudgetRatio': upgradeBudgetRatio,
    'upgradeCooldownFrames': upgradeCooldownFrames,
    'upgradeStableFrames': upgradeStableFrames,
  };

  factory PlaybackFrameBudgetPolicy.fromJson(Object? json) {
    final map = asJsonObject(json, 'PlaybackFrameBudgetPolicy');
    return PlaybackFrameBudgetPolicy(
      targetFps: PlaybackTargetFps.fromWire(requireString(map, 'targetFps')),
      ewmaAlpha: requireDouble(map, 'ewmaAlpha'),
      downgradeBudgetRatio: requireDouble(map, 'downgradeBudgetRatio'),
      downgradeConsecutiveDrops: requireInt(map, 'downgradeConsecutiveDrops'),
      overlayPressureThreshold: requireInt(map, 'overlayPressureThreshold'),
      overlayPressureBudgetScale: requireDouble(
        map,
        'overlayPressureBudgetScale',
      ),
      upgradeBudgetRatio: requireDouble(map, 'upgradeBudgetRatio'),
      upgradeStableFrames: requireInt(map, 'upgradeStableFrames'),
      upgradeCooldownFrames: requireInt(map, 'upgradeCooldownFrames'),
      skipBudgetRatio: requireDouble(map, 'skipBudgetRatio'),
    );
  }

  String toCanonicalJson() => canonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlaybackFrameBudgetPolicy &&
      other.targetFps == targetFps &&
      other.ewmaAlpha == ewmaAlpha &&
      other.downgradeBudgetRatio == downgradeBudgetRatio &&
      other.downgradeConsecutiveDrops == downgradeConsecutiveDrops &&
      other.overlayPressureThreshold == overlayPressureThreshold &&
      other.overlayPressureBudgetScale == overlayPressureBudgetScale &&
      other.upgradeBudgetRatio == upgradeBudgetRatio &&
      other.upgradeStableFrames == upgradeStableFrames &&
      other.upgradeCooldownFrames == upgradeCooldownFrames &&
      other.skipBudgetRatio == skipBudgetRatio;

  @override
  int get hashCode => Object.hash(
    targetFps,
    ewmaAlpha,
    downgradeBudgetRatio,
    downgradeConsecutiveDrops,
    overlayPressureThreshold,
    overlayPressureBudgetScale,
    upgradeBudgetRatio,
    upgradeStableFrames,
    upgradeCooldownFrames,
    skipBudgetRatio,
  );
}

/// One observed playback frame. The engine never reads a wall clock itself.
final class PlaybackFrameSample {
  PlaybackFrameSample({
    required this.frameIndex,
    required this.frameTimeMs,
    this.dropped,
    required this.activeOverlayTracks,
    required this.hasPrerenderCache,
    required this.hasProxySource,
    this.playbackRate = 1.0,
  }) {
    requireFinite(frameTimeMs, 'frameTimeMs');
    if (frameTimeMs < 0.0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'frameTimeMs must be >= 0',
      );
    }
    if (activeOverlayTracks < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'activeOverlayTracks must be >= 0',
      );
    }
    requireFinite(playbackRate, 'playbackRate');
  }

  final int frameIndex;

  /// Wall time spent producing this frame, in milliseconds.
  final double frameTimeMs;

  /// Optional explicit drop flag. When omitted the engine classifies the
  /// frame as dropped if [frameTimeMs] is strictly greater than the budget.
  final bool? dropped;

  final int activeOverlayTracks;
  final bool hasPrerenderCache;
  final bool hasProxySource;

  /// Signed J-K-L playback rate (`-8` … `8`). Informational on the sample.
  final double playbackRate;

  Map<String, Object?> toJson() => {
    'activeOverlayTracks': activeOverlayTracks,
    'dropped': dropped,
    'frameIndex': frameIndex,
    'frameTimeMs': frameTimeMs,
    'hasPrerenderCache': hasPrerenderCache,
    'hasProxySource': hasProxySource,
    'playbackRate': playbackRate,
  };

  factory PlaybackFrameSample.fromJson(Object? json) {
    final map = asJsonObject(json, 'PlaybackFrameSample');
    return PlaybackFrameSample(
      frameIndex: requireInt(map, 'frameIndex'),
      frameTimeMs: requireDouble(map, 'frameTimeMs'),
      dropped: optionalBool(map, 'dropped'),
      activeOverlayTracks: requireInt(map, 'activeOverlayTracks'),
      hasPrerenderCache: requireBool(map, 'hasPrerenderCache'),
      hasProxySource: requireBool(map, 'hasProxySource'),
      playbackRate: requireDouble(map, 'playbackRate'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlaybackFrameSample &&
      other.frameIndex == frameIndex &&
      other.frameTimeMs == frameTimeMs &&
      other.dropped == dropped &&
      other.activeOverlayTracks == activeOverlayTracks &&
      other.hasPrerenderCache == hasPrerenderCache &&
      other.hasProxySource == hasProxySource &&
      other.playbackRate == playbackRate;

  @override
  int get hashCode => Object.hash(
    frameIndex,
    frameTimeMs,
    dropped,
    activeOverlayTracks,
    hasPrerenderCache,
    hasProxySource,
    playbackRate,
  );
}

/// Deterministic decision produced by [PlaybackFrameBudgetEngine.recordFrame].
final class PlaybackFrameDecision {
  PlaybackFrameDecision({
    required this.frameIndex,
    required this.quality,
    required this.previousQuality,
    required this.ewmaFrameTimeMs,
    required this.frameBudgetMs,
    required this.consecutiveDroppedFrames,
    required this.consecutiveStableFrames,
    required this.stableFramesSinceChange,
    required this.framesSinceQualityChange,
    required this.frameDropped,
    required this.shouldDropFrame,
    required this.skipFrameCount,
    required this.sourcePreference,
    required this.action,
    required List<PlaybackDecisionReason> reasons,
    required this.activeOverlayTracks,
    required this.hasPrerenderCache,
    required this.hasProxySource,
    required this.playbackRate,
  }) : reasons = unmodifiableList(reasons) {
    if (skipFrameCount < 0) {
      throw const PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidField,
        'skipFrameCount must be >= 0',
      );
    }
    requireFinite(ewmaFrameTimeMs, 'ewmaFrameTimeMs');
    requireFinite(frameBudgetMs, 'frameBudgetMs');
  }

  final int frameIndex;
  final AdaptivePreviewQuality quality;
  final AdaptivePreviewQuality previousQuality;
  final double ewmaFrameTimeMs;
  final double frameBudgetMs;
  final int consecutiveDroppedFrames;
  final int consecutiveStableFrames;

  /// Stable (non-dropped) frames observed since the last quality change.
  final int stableFramesSinceChange;
  final int framesSinceQualityChange;

  /// Whether this sample itself was classified as a dropped frame.
  final bool frameDropped;

  /// Whether the engine recommends skipping to catch up.
  final bool shouldDropFrame;
  final int skipFrameCount;
  final PlaybackFrameSourcePreference sourcePreference;
  final PlaybackFrameAction action;
  final List<PlaybackDecisionReason> reasons;
  final int activeOverlayTracks;
  final bool hasPrerenderCache;
  final bool hasProxySource;
  final double playbackRate;

  /// Stable wire codes, in enum declaration order.
  List<String> get reasonCodes => [
    for (final reason in reasons) reason.wireName,
  ];

  /// English, semicolon-separated explanation of [reasons].
  String get summary => reasons.map((reason) => reason.messageEn).join('; ');

  Map<String, Object?> toJson() => {
    'action': action.wireName,
    'activeOverlayTracks': activeOverlayTracks,
    'consecutiveDroppedFrames': consecutiveDroppedFrames,
    'consecutiveStableFrames': consecutiveStableFrames,
    'ewmaFrameTimeMs': ewmaFrameTimeMs,
    'frameBudgetMs': frameBudgetMs,
    'frameDropped': frameDropped,
    'frameIndex': frameIndex,
    'framesSinceQualityChange': framesSinceQualityChange,
    'hasPrerenderCache': hasPrerenderCache,
    'hasProxySource': hasProxySource,
    'playbackRate': playbackRate,
    'previousQuality': previousQuality.wireName,
    'quality': quality.wireName,
    'reasons': [for (final reason in reasons) reason.wireName],
    'shouldDropFrame': shouldDropFrame,
    'skipFrameCount': skipFrameCount,
    'sourcePreference': sourcePreference.wireName,
    'stableFramesSinceChange': stableFramesSinceChange,
  };

  factory PlaybackFrameDecision.fromJson(Object? json) {
    final map = asJsonObject(json, 'PlaybackFrameDecision');
    return PlaybackFrameDecision(
      frameIndex: requireInt(map, 'frameIndex'),
      quality: AdaptivePreviewQuality.fromWire(requireString(map, 'quality')),
      previousQuality: AdaptivePreviewQuality.fromWire(
        requireString(map, 'previousQuality'),
      ),
      ewmaFrameTimeMs: requireDouble(map, 'ewmaFrameTimeMs'),
      frameBudgetMs: requireDouble(map, 'frameBudgetMs'),
      consecutiveDroppedFrames: requireInt(map, 'consecutiveDroppedFrames'),
      consecutiveStableFrames: requireInt(map, 'consecutiveStableFrames'),
      stableFramesSinceChange: requireInt(map, 'stableFramesSinceChange'),
      framesSinceQualityChange: requireInt(map, 'framesSinceQualityChange'),
      frameDropped: requireBool(map, 'frameDropped'),
      shouldDropFrame: requireBool(map, 'shouldDropFrame'),
      skipFrameCount: requireInt(map, 'skipFrameCount'),
      sourcePreference: PlaybackFrameSourcePreference.fromWire(
        requireString(map, 'sourcePreference'),
      ),
      action: PlaybackFrameAction.fromWire(requireString(map, 'action')),
      reasons: [
        for (final item in requireList(map, 'reasons'))
          PlaybackDecisionReason.fromWire('$item'),
      ],
      activeOverlayTracks: requireInt(map, 'activeOverlayTracks'),
      hasPrerenderCache: requireBool(map, 'hasPrerenderCache'),
      hasProxySource: requireBool(map, 'hasProxySource'),
      playbackRate: requireDouble(map, 'playbackRate'),
    );
  }

  String toCanonicalJson() => canonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlaybackFrameDecision &&
      other.frameIndex == frameIndex &&
      other.quality == quality &&
      other.previousQuality == previousQuality &&
      other.ewmaFrameTimeMs == ewmaFrameTimeMs &&
      other.frameBudgetMs == frameBudgetMs &&
      other.consecutiveDroppedFrames == consecutiveDroppedFrames &&
      other.consecutiveStableFrames == consecutiveStableFrames &&
      other.stableFramesSinceChange == stableFramesSinceChange &&
      other.framesSinceQualityChange == framesSinceQualityChange &&
      other.frameDropped == frameDropped &&
      other.shouldDropFrame == shouldDropFrame &&
      other.skipFrameCount == skipFrameCount &&
      other.sourcePreference == sourcePreference &&
      other.action == action &&
      listEquals(other.reasons, reasons) &&
      other.activeOverlayTracks == activeOverlayTracks &&
      other.hasPrerenderCache == hasPrerenderCache &&
      other.hasProxySource == hasProxySource &&
      other.playbackRate == playbackRate;

  @override
  int get hashCode => Object.hash(
    frameIndex,
    quality,
    previousQuality,
    ewmaFrameTimeMs,
    frameBudgetMs,
    consecutiveDroppedFrames,
    consecutiveStableFrames,
    stableFramesSinceChange,
    framesSinceQualityChange,
    frameDropped,
    shouldDropFrame,
    skipFrameCount,
    sourcePreference,
    action,
    Object.hashAll(reasons),
    activeOverlayTracks,
    hasPrerenderCache,
    hasProxySource,
    playbackRate,
  );
}

/// Immutable copy of the engine's configuration and counters.
final class PlaybackFrameBudgetSnapshot {
  PlaybackFrameBudgetSnapshot({
    required this.policy,
    required this.quality,
    required this.ewmaFrameTimeMs,
    required this.consecutiveDroppedFrames,
    required this.consecutiveStableFrames,
    required this.stableFramesSinceChange,
    required this.framesSinceQualityChange,
    required this.totalFramesRecorded,
    this.lastDecision,
  });

  final PlaybackFrameBudgetPolicy policy;
  final AdaptivePreviewQuality quality;

  /// `null` before the first sample has been recorded.
  final double? ewmaFrameTimeMs;
  final int consecutiveDroppedFrames;
  final int consecutiveStableFrames;
  final int stableFramesSinceChange;
  final int framesSinceQualityChange;
  final int totalFramesRecorded;
  final PlaybackFrameDecision? lastDecision;

  Map<String, Object?> toJson() => {
    'consecutiveDroppedFrames': consecutiveDroppedFrames,
    'consecutiveStableFrames': consecutiveStableFrames,
    'ewmaFrameTimeMs': ewmaFrameTimeMs,
    'framesSinceQualityChange': framesSinceQualityChange,
    'lastDecision': lastDecision?.toJson(),
    'policy': policy.toJson(),
    'quality': quality.wireName,
    'schema': PlaybackFrameBudgetEngine.schemaId,
    'stableFramesSinceChange': stableFramesSinceChange,
    'totalFramesRecorded': totalFramesRecorded,
  };

  factory PlaybackFrameBudgetSnapshot.fromJson(Object? json) {
    final map = asJsonObject(json, 'PlaybackFrameBudgetSnapshot');
    final lastRaw = map['lastDecision'];
    return PlaybackFrameBudgetSnapshot(
      policy: PlaybackFrameBudgetPolicy.fromJson(requirePresent(map, 'policy')),
      quality: AdaptivePreviewQuality.fromWire(requireString(map, 'quality')),
      ewmaFrameTimeMs: optionalDouble(map, 'ewmaFrameTimeMs'),
      consecutiveDroppedFrames: requireInt(map, 'consecutiveDroppedFrames'),
      consecutiveStableFrames: requireInt(map, 'consecutiveStableFrames'),
      stableFramesSinceChange: requireInt(map, 'stableFramesSinceChange'),
      framesSinceQualityChange: requireInt(map, 'framesSinceQualityChange'),
      totalFramesRecorded: requireInt(map, 'totalFramesRecorded'),
      lastDecision: lastRaw == null
          ? null
          : PlaybackFrameDecision.fromJson(lastRaw),
    );
  }

  String toCanonicalJson() => canonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlaybackFrameBudgetSnapshot &&
      other.policy == policy &&
      other.quality == quality &&
      other.ewmaFrameTimeMs == ewmaFrameTimeMs &&
      other.consecutiveDroppedFrames == consecutiveDroppedFrames &&
      other.consecutiveStableFrames == consecutiveStableFrames &&
      other.stableFramesSinceChange == stableFramesSinceChange &&
      other.framesSinceQualityChange == framesSinceQualityChange &&
      other.totalFramesRecorded == totalFramesRecorded &&
      other.lastDecision == lastDecision;

  @override
  int get hashCode => Object.hash(
    policy,
    quality,
    ewmaFrameTimeMs,
    consecutiveDroppedFrames,
    consecutiveStableFrames,
    stableFramesSinceChange,
    framesSinceQualityChange,
    totalFramesRecorded,
    lastDecision,
  );
}

/// Deterministic multi-track playback frame-budget engine.
///
/// All timing inputs are supplied by the caller. The engine never reads a
/// wall clock or a random source.
final class PlaybackFrameBudgetEngine {
  PlaybackFrameBudgetEngine({
    PlaybackFrameBudgetPolicy? policy,
    this.initialQuality = AdaptivePreviewQuality.full,
  }) : _policy = policy ?? PlaybackFrameBudgetPolicy.defaults,
       _quality = initialQuality;

  /// Canonical snapshot schema identifier.
  static const schemaId = 'playback-frame-budget-v1';

  final AdaptivePreviewQuality initialQuality;

  PlaybackFrameBudgetPolicy _policy;
  AdaptivePreviewQuality _quality;
  double? _ewmaFrameTimeMs;
  int _consecutiveDroppedFrames = 0;
  int _consecutiveStableFrames = 0;
  int _stableFramesSinceChange = 0;
  int _framesSinceQualityChange = 0;
  int _totalFramesRecorded = 0;
  PlaybackFrameDecision? _lastDecision;

  PlaybackFrameBudgetPolicy get policy => _policy;
  AdaptivePreviewQuality get quality => _quality;
  double? get ewmaFrameTimeMs => _ewmaFrameTimeMs;
  double get frameBudgetMs => _policy.frameBudgetMs;

  /// Switch the target cadence. EWMA and quality are preserved until the
  /// next [recordFrame] re-evaluates them against the new budget.
  void setTargetFps(PlaybackTargetFps fps) {
    _policy = _policy.copyWith(targetFps: fps);
  }

  /// Switch the target cadence from an integer frames-per-second value.
  void setTargetFramesPerSecond(int fps) {
    setTargetFps(PlaybackTargetFps.fromFramesPerSecond(fps));
  }

  /// Clear counters and EWMA. Quality is restored to [initialQuality]
  /// unless an override is supplied.
  void reset({AdaptivePreviewQuality? quality}) {
    _quality = quality ?? initialQuality;
    _ewmaFrameTimeMs = null;
    _consecutiveDroppedFrames = 0;
    _consecutiveStableFrames = 0;
    _stableFramesSinceChange = 0;
    _framesSinceQualityChange = 0;
    _totalFramesRecorded = 0;
    _lastDecision = null;
  }

  /// Ingest one frame of telemetry and return the resulting decision.
  PlaybackFrameDecision recordFrame(PlaybackFrameSample sample) {
    final budget = _policy.frameBudgetMs;
    final dropped = sample.dropped ?? (sample.frameTimeMs > budget);
    final previousQuality = _quality;

    if (_ewmaFrameTimeMs == null) {
      _ewmaFrameTimeMs = sample.frameTimeMs;
    } else {
      _ewmaFrameTimeMs =
          _policy.ewmaAlpha * sample.frameTimeMs +
          (1.0 - _policy.ewmaAlpha) * _ewmaFrameTimeMs!;
    }

    if (dropped) {
      _consecutiveDroppedFrames += 1;
      _consecutiveStableFrames = 0;
      _stableFramesSinceChange = 0;
    } else {
      _consecutiveDroppedFrames = 0;
      _consecutiveStableFrames += 1;
      _stableFramesSinceChange += 1;
    }
    _framesSinceQualityChange += 1;
    _totalFramesRecorded += 1;

    final ewma = _ewmaFrameTimeMs!;
    final overlayPressure =
        sample.activeOverlayTracks >= _policy.overlayPressureThreshold;
    final effectiveDowngradeRatio = overlayPressure
        ? _policy.downgradeBudgetRatio * _policy.overlayPressureBudgetScale
        : _policy.downgradeBudgetRatio;
    final overBudget = ewma > budget * effectiveDowngradeRatio;
    final dropStreak =
        _consecutiveDroppedFrames >= _policy.downgradeConsecutiveDrops;

    final reasons = <PlaybackDecisionReason>[];
    var qualityChanged = false;

    if (overBudget || dropStreak) {
      if (overBudget) {
        reasons.add(PlaybackDecisionReason.ewmaOverBudget);
      }
      if (dropStreak) {
        reasons.add(PlaybackDecisionReason.consecutiveDrops);
      }
      if (overlayPressure) {
        reasons.add(PlaybackDecisionReason.overlayPressure);
      }
      if (_quality == AdaptivePreviewQuality.draft) {
        reasons.add(PlaybackDecisionReason.atDraftFloor);
      } else {
        _quality = _quality.stepDown();
        qualityChanged = true;
        reasons.add(PlaybackDecisionReason.qualityDowngraded);
      }
    } else {
      if (ewma <= budget) {
        reasons.add(PlaybackDecisionReason.withinBudget);
      }
      if (overlayPressure) {
        reasons.add(PlaybackDecisionReason.overlayPressure);
      }
      if (_quality == AdaptivePreviewQuality.full) {
        reasons.add(PlaybackDecisionReason.atFullCeiling);
      } else {
        final ewmaOk = ewma < budget * _policy.upgradeBudgetRatio;
        final stableOk =
            _stableFramesSinceChange >= _policy.upgradeStableFrames;
        final cooldownOk =
            _framesSinceQualityChange >= _policy.upgradeCooldownFrames;
        if (!ewmaOk) {
          reasons.add(PlaybackDecisionReason.hysteresisHold);
        }
        if (!stableOk) {
          reasons.add(PlaybackDecisionReason.awaitingStableFrames);
        }
        if (!cooldownOk) {
          reasons.add(PlaybackDecisionReason.cooldownHold);
        }
        if (ewmaOk && stableOk && cooldownOk) {
          _quality = _quality.stepUp();
          qualityChanged = true;
          reasons.add(PlaybackDecisionReason.qualityUpgraded);
        }
      }
    }

    if (qualityChanged) {
      _framesSinceQualityChange = 0;
      _stableFramesSinceChange = 0;
    }

    final underPressure =
        overBudget ||
        dropStreak ||
        overlayPressure ||
        _quality != AdaptivePreviewQuality.full;
    late final PlaybackFrameSourcePreference source;
    if (sample.hasPrerenderCache) {
      source = PlaybackFrameSourcePreference.prerenderCache;
      reasons.add(PlaybackDecisionReason.preferPrerender);
    } else if (sample.hasProxySource && underPressure) {
      source = PlaybackFrameSourcePreference.proxyMedia;
      reasons.add(PlaybackDecisionReason.preferProxy);
    } else {
      source = PlaybackFrameSourcePreference.originalMedia;
      reasons.add(PlaybackDecisionReason.preferOriginal);
    }

    final shouldSkip = dropStreak || ewma >= budget * _policy.skipBudgetRatio;
    var skipCount = 0;
    if (shouldSkip) {
      skipCount = math.max(1, (ewma / budget).floor() - 1);
      reasons.add(PlaybackDecisionReason.skipToRecover);
    }

    final action = shouldSkip
        ? PlaybackFrameAction.skipFrame
        : switch (source) {
            PlaybackFrameSourcePreference.prerenderCache =>
              PlaybackFrameAction.usePrerender,
            PlaybackFrameSourcePreference.proxyMedia =>
              PlaybackFrameAction.useProxy,
            PlaybackFrameSourcePreference.originalMedia =>
              PlaybackFrameAction.render,
          };

    reasons.sort((a, b) => a.index.compareTo(b.index));
    final unique = <PlaybackDecisionReason>[];
    for (final reason in reasons) {
      if (unique.isEmpty || unique.last != reason) {
        unique.add(reason);
      }
    }

    final decision = PlaybackFrameDecision(
      frameIndex: sample.frameIndex,
      quality: _quality,
      previousQuality: previousQuality,
      ewmaFrameTimeMs: ewma,
      frameBudgetMs: budget,
      consecutiveDroppedFrames: _consecutiveDroppedFrames,
      consecutiveStableFrames: _consecutiveStableFrames,
      stableFramesSinceChange: _stableFramesSinceChange,
      framesSinceQualityChange: _framesSinceQualityChange,
      frameDropped: dropped,
      shouldDropFrame: shouldSkip,
      skipFrameCount: skipCount,
      sourcePreference: source,
      action: action,
      reasons: unique,
      activeOverlayTracks: sample.activeOverlayTracks,
      hasPrerenderCache: sample.hasPrerenderCache,
      hasProxySource: sample.hasProxySource,
      playbackRate: sample.playbackRate,
    );
    _lastDecision = decision;
    return decision;
  }

  /// Isolated, immutable copy of the current counters and last decision.
  PlaybackFrameBudgetSnapshot snapshot() {
    return PlaybackFrameBudgetSnapshot(
      policy: _policy,
      quality: _quality,
      ewmaFrameTimeMs: _ewmaFrameTimeMs,
      consecutiveDroppedFrames: _consecutiveDroppedFrames,
      consecutiveStableFrames: _consecutiveStableFrames,
      stableFramesSinceChange: _stableFramesSinceChange,
      framesSinceQualityChange: _framesSinceQualityChange,
      totalFramesRecorded: _totalFramesRecorded,
      lastDecision: _lastDecision,
    );
  }

  Map<String, Object?> toJson() => snapshot().toJson();

  String toCanonicalJson() => canonicalJson(toJson());

  /// Restore an engine from a snapshot or canonical JSON object.
  factory PlaybackFrameBudgetEngine.fromJson(Object? json) {
    final snap = PlaybackFrameBudgetSnapshot.fromJson(json);
    final engine = PlaybackFrameBudgetEngine(
      policy: snap.policy,
      initialQuality: snap.quality,
    );
    engine._quality = snap.quality;
    engine._ewmaFrameTimeMs = snap.ewmaFrameTimeMs;
    engine._consecutiveDroppedFrames = snap.consecutiveDroppedFrames;
    engine._consecutiveStableFrames = snap.consecutiveStableFrames;
    engine._stableFramesSinceChange = snap.stableFramesSinceChange;
    engine._framesSinceQualityChange = snap.framesSinceQualityChange;
    engine._totalFramesRecorded = snap.totalFramesRecorded;
    engine._lastDecision = snap.lastDecision;
    return engine;
  }

  /// Restore an engine from a canonical JSON string.
  factory PlaybackFrameBudgetEngine.fromCanonicalJson(String source) {
    Object? decoded;
    try {
      decoded = decodeJsonValue(source);
    } on FormatException catch (error) {
      throw PlaybackBudgetException(
        PlaybackBudgetErrorCode.invalidJson,
        error.message,
      );
    }
    return PlaybackFrameBudgetEngine.fromJson(decoded);
  }
}
