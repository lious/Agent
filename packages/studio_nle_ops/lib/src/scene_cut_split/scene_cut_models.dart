/// Per-frame change samples, detected cuts, suppressed candidates,
/// shot-table entries, NLE split actions, and FFmpeg slice commands.
/// Web-safe: no dart:io.
library;

import 'scene_cut_split_json.dart';

/// Kind of an accepted scene transition.
enum SceneCutKind {
  /// Instantaneous hard cut.
  hardCut('hardCut'),

  /// Mid-amplitude dissolve / fade / gradual transition.
  dissolve('dissolve');

  const SceneCutKind(this.id);

  /// Stable wire key (`hardCut` / `dissolve`).
  final String id;

  static SceneCutKind fromId(String id) {
    for (final value in SceneCutKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'kind', 'unknown scene-cut kind');
  }

  static SceneCutKind fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'kind', 'must be a string');
    }
    return fromId(json);
  }
}

/// Why a candidate cut was suppressed.
enum SuppressedCutReason {
  /// High-score flash-white transient plus recovery pulse.
  flashWhiteDebounce('flash_white_debounce'),

  /// High-score flash-black transient plus recovery pulse.
  flashBlackDebounce('flash_black_debounce'),

  /// Candidate would produce a shot shorter than the minimum duration.
  tooShortShot('too_short_shot'),

  /// Mid-amplitude peak that did not form a dissolve or hard cut.
  belowThreshold('below_threshold');

  const SuppressedCutReason(this.id);

  /// Stable wire key.
  final String id;

  static SuppressedCutReason fromId(String id) {
    for (final value in SuppressedCutReason.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'reason', 'unknown suppressed-cut reason');
  }

  static SuppressedCutReason fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'reason', 'must be a string');
    }
    return fromId(json);
  }
}

double _unitScore(double value, String name) {
  requireInRange(value, name, 0, 1);
  return canonicalDouble(value, name);
}

/// One frame of scene-change / luma / histogram evidence.
final class FrameChangeSample {
  FrameChangeSample({
    required int frameIndex,
    required int timestampMs,
    required double sceneScore,
    required double lumaMean,
    double? histogramDiff,
  }) : frameIndex = _nonNegative(frameIndex, 'frameIndex'),
       timestampMs = _nonNegative(timestampMs, 'timestampMs'),
       sceneScore = _unitScore(sceneScore, 'sceneScore'),
       lumaMean = _unitScore(lumaMean, 'lumaMean'),
       histogramDiff = _unitScore(histogramDiff ?? sceneScore, 'histogramDiff');

  static const jsonKeys = <String>[
    'frameIndex',
    'histogramDiff',
    'lumaMean',
    'sceneScore',
    'timestampMs',
  ];

  /// Non-negative frame index. Samples in a sequence are strictly
  /// increasing in this field.
  final int frameIndex;

  /// Non-negative millisecond timestamp. Samples in a sequence are
  /// strictly increasing in this field.
  final int timestampMs;

  /// Inter-frame scene-change score in `[0, 1]`.
  final double sceneScore;

  /// Mean luma of the current frame in `[0, 1]`.
  final double lumaMean;

  /// Luma-histogram difference in `[0, 1]`. Defaults to [sceneScore].
  final double histogramDiff;

  FrameChangeSample copyWith({
    int? frameIndex,
    int? timestampMs,
    double? sceneScore,
    double? lumaMean,
    double? histogramDiff,
  }) {
    return FrameChangeSample(
      frameIndex: frameIndex ?? this.frameIndex,
      timestampMs: timestampMs ?? this.timestampMs,
      sceneScore: sceneScore ?? this.sceneScore,
      lumaMean: lumaMean ?? this.lumaMean,
      histogramDiff: histogramDiff ?? this.histogramDiff,
    );
  }

  Map<String, Object?> toJson() => {
    'frameIndex': frameIndex,
    'histogramDiff': canonicalDouble(histogramDiff, 'histogramDiff'),
    'lumaMean': canonicalDouble(lumaMean, 'lumaMean'),
    'sceneScore': canonicalDouble(sceneScore, 'sceneScore'),
    'timestampMs': timestampMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FrameChangeSample.fromJson(Map<String, Object?> json) =>
      FrameChangeSample(
        frameIndex: requireJsonInt(json, 'frameIndex'),
        timestampMs: requireJsonInt(json, 'timestampMs'),
        sceneScore: requireJsonFinite(json, 'sceneScore'),
        lumaMean: requireJsonFinite(json, 'lumaMean'),
        histogramDiff: requireJsonFinite(json, 'histogramDiff'),
      );

  @override
  bool operator ==(Object other) =>
      other is FrameChangeSample &&
      other.frameIndex == frameIndex &&
      other.timestampMs == timestampMs &&
      other.sceneScore == sceneScore &&
      other.lumaMean == lumaMean &&
      other.histogramDiff == histogramDiff;

  @override
  int get hashCode =>
      Object.hash(frameIndex, timestampMs, sceneScore, lumaMean, histogramDiff);

  @override
  String toString() =>
      'FrameChangeSample(frame: $frameIndex, t: $timestampMs, '
      'score: $sceneScore, luma: $lumaMean)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// A single accepted hard cut or dissolve.
final class DetectedSceneCut {
  DetectedSceneCut({
    required int cutIndex,
    required int frameIndex,
    required int timestampMs,
    required int rawTimestampMs,
    required this.kind,
    required double score,
    required double histogramDiff,
    required double confidence,
    int dissolveSpanMs = 0,
  }) : cutIndex = _nonNegative(cutIndex, 'cutIndex'),
       frameIndex = _nonNegative(frameIndex, 'frameIndex'),
       timestampMs = _nonNegative(timestampMs, 'timestampMs'),
       rawTimestampMs = _nonNegative(rawTimestampMs, 'rawTimestampMs'),
       score = _unitScore(score, 'score'),
       histogramDiff = _unitScore(histogramDiff, 'histogramDiff'),
       confidence = _unitScore(confidence, 'confidence'),
       dissolveSpanMs = _nonNegative(dissolveSpanMs, 'dissolveSpanMs') {
    if (kind == SceneCutKind.hardCut && this.dissolveSpanMs != 0) {
      throw ArgumentError.value(
        this.dissolveSpanMs,
        'dissolveSpanMs',
        'must be 0 for a hard cut',
      );
    }
  }

  static const jsonKeys = <String>[
    'confidence',
    'cutIndex',
    'dissolveSpanMs',
    'frameIndex',
    'histogramDiff',
    'kind',
    'rawTimestampMs',
    'score',
    'timestampMs',
  ];

  /// 0-based index in the accepted-cut list.
  final int cutIndex;

  /// Frame index of the (aligned) cut.
  final int frameIndex;

  /// Frame-rate-aligned millisecond timestamp.
  final int timestampMs;

  /// Original sample timestamp, before frame-rate alignment.
  final int rawTimestampMs;

  /// Hard cut or dissolve.
  final SceneCutKind kind;

  /// Peak / representative scene-change score.
  final double score;

  /// Histogram difference at the cut frame (or peak of a dissolve).
  final double histogramDiff;

  /// Confidence in `[0, 1]`.
  final double confidence;

  /// Dissolve span in milliseconds; `0` for a hard cut.
  final int dissolveSpanMs;

  Map<String, Object?> toJson() => {
    'confidence': canonicalDouble(confidence, 'confidence'),
    'cutIndex': cutIndex,
    'dissolveSpanMs': dissolveSpanMs,
    'frameIndex': frameIndex,
    'histogramDiff': canonicalDouble(histogramDiff, 'histogramDiff'),
    'kind': kind.id,
    'rawTimestampMs': rawTimestampMs,
    'score': canonicalDouble(score, 'score'),
    'timestampMs': timestampMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory DetectedSceneCut.fromJson(Map<String, Object?> json) =>
      DetectedSceneCut(
        cutIndex: requireJsonInt(json, 'cutIndex'),
        frameIndex: requireJsonInt(json, 'frameIndex'),
        timestampMs: requireJsonInt(json, 'timestampMs'),
        rawTimestampMs: requireJsonInt(json, 'rawTimestampMs'),
        kind: SceneCutKind.fromJson(json['kind']),
        score: requireJsonFinite(json, 'score'),
        histogramDiff: requireJsonFinite(json, 'histogramDiff'),
        confidence: requireJsonFinite(json, 'confidence'),
        dissolveSpanMs: requireJsonInt(json, 'dissolveSpanMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is DetectedSceneCut &&
      other.cutIndex == cutIndex &&
      other.frameIndex == frameIndex &&
      other.timestampMs == timestampMs &&
      other.rawTimestampMs == rawTimestampMs &&
      other.kind == kind &&
      other.score == score &&
      other.histogramDiff == histogramDiff &&
      other.confidence == confidence &&
      other.dissolveSpanMs == dissolveSpanMs;

  @override
  int get hashCode => Object.hash(
    cutIndex,
    frameIndex,
    timestampMs,
    rawTimestampMs,
    kind,
    score,
    histogramDiff,
    confidence,
    dissolveSpanMs,
  );

  @override
  String toString() =>
      'DetectedSceneCut(#$cutIndex ${kind.id} @ $timestampMs, '
      'score: $score)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// A candidate cut that was considered and then suppressed.
final class SuppressedCutCandidate {
  SuppressedCutCandidate({
    required int frameIndex,
    required int timestampMs,
    required double score,
    required this.reason,
  }) : frameIndex = _nonNegative(frameIndex, 'frameIndex'),
       timestampMs = _nonNegative(timestampMs, 'timestampMs'),
       score = _unitScore(score, 'score');

  static const jsonKeys = <String>[
    'frameIndex',
    'reason',
    'score',
    'timestampMs',
  ];

  final int frameIndex;
  final int timestampMs;
  final double score;
  final SuppressedCutReason reason;

  Map<String, Object?> toJson() => {
    'frameIndex': frameIndex,
    'reason': reason.id,
    'score': canonicalDouble(score, 'score'),
    'timestampMs': timestampMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SuppressedCutCandidate.fromJson(Map<String, Object?> json) =>
      SuppressedCutCandidate(
        frameIndex: requireJsonInt(json, 'frameIndex'),
        timestampMs: requireJsonInt(json, 'timestampMs'),
        score: requireJsonFinite(json, 'score'),
        reason: SuppressedCutReason.fromJson(json['reason']),
      );

  @override
  bool operator ==(Object other) =>
      other is SuppressedCutCandidate &&
      other.frameIndex == frameIndex &&
      other.timestampMs == timestampMs &&
      other.score == score &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(frameIndex, timestampMs, score, reason);

  @override
  String toString() =>
      'SuppressedCutCandidate(@ $timestampMs, ${reason.id}, '
      'score: $score)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// Half-open millisecond range `[startMs, endMs)`.
final class ClipRangeMs {
  ClipRangeMs({required int startMs, required int endMs})
    : startMs = _nonNegative(startMs, 'startMs'),
      endMs = _nonNegative(endMs, 'endMs') {
    if (this.endMs < this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be >= startMs ($startMs)',
      );
    }
  }

  static const jsonKeys = <String>['endMs', 'startMs'];

  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {'endMs': endMs, 'startMs': startMs};

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory ClipRangeMs.fromJson(Map<String, Object?> json) => ClipRangeMs(
    startMs: requireJsonInt(json, 'startMs'),
    endMs: requireJsonInt(json, 'endMs'),
  );

  @override
  bool operator ==(Object other) =>
      other is ClipRangeMs && other.startMs == startMs && other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);

  @override
  String toString() => 'ClipRangeMs([$startMs, $endMs))';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// One detected shot covering a contiguous range of the source.
final class DetectedShotSegment {
  DetectedShotSegment({
    required int shotIndex,
    required String shotId,
    required int startFrame,
    required int endFrame,
    required int startMs,
    required int endMs,
    this.entryCutKind,
    required double averageSceneScore,
  }) : shotIndex = _nonNegative(shotIndex, 'shotIndex'),
       shotId = requireNonEmptyString(shotId, 'shotId'),
       startFrame = _nonNegative(startFrame, 'startFrame'),
       endFrame = _nonNegative(endFrame, 'endFrame'),
       startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs'),
       averageSceneScore = _unitScore(averageSceneScore, 'averageSceneScore'),
       durationMs = _nonNegative(endMs - startMs, 'durationMs') {
    if (this.endFrame < this.startFrame) {
      throw ArgumentError.value(
        this.endFrame,
        'endFrame',
        'must be >= startFrame ($startFrame)',
      );
    }
    if (this.endMs < this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be >= startMs ($startMs)',
      );
    }
    if (this.shotIndex == 0 && entryCutKind != null) {
      throw ArgumentError.value(
        entryCutKind,
        'entryCutKind',
        'must be null for the first shot (timeline start)',
      );
    }
    if (this.shotIndex > 0 && entryCutKind == null) {
      throw ArgumentError.value(
        entryCutKind,
        'entryCutKind',
        'must be set for shots after the first',
      );
    }
  }

  static const jsonKeys = <String>[
    'averageSceneScore',
    'durationMs',
    'endFrame',
    'endMs',
    'entryCutKind',
    'shotId',
    'shotIndex',
    'startFrame',
    'startMs',
  ];

  /// 0-based shot index.
  final int shotIndex;

  /// Stable identifier such as `shot_001`.
  final String shotId;

  /// Inclusive start frame index.
  final int startFrame;

  /// Exclusive end frame index.
  final int endFrame;

  /// Inclusive start timestamp, in milliseconds.
  final int startMs;

  /// Exclusive end timestamp, in milliseconds.
  final int endMs;

  /// Shot duration (`endMs - startMs`).
  final int durationMs;

  /// Kind of the cut that opens this shot; `null` for the first shot
  /// (timeline start).
  final SceneCutKind? entryCutKind;

  /// Mean scene-change score of samples inside this shot.
  final double averageSceneScore;

  Map<String, Object?> toJson() => {
    'averageSceneScore': canonicalDouble(
      averageSceneScore,
      'averageSceneScore',
    ),
    'durationMs': durationMs,
    'endFrame': endFrame,
    'endMs': endMs,
    'entryCutKind': entryCutKind?.id,
    'shotId': shotId,
    'shotIndex': shotIndex,
    'startFrame': startFrame,
    'startMs': startMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory DetectedShotSegment.fromJson(Map<String, Object?> json) {
    final rawKind = json['entryCutKind'];
    return DetectedShotSegment(
      shotIndex: requireJsonInt(json, 'shotIndex'),
      shotId: requireJsonString(json, 'shotId'),
      startFrame: requireJsonInt(json, 'startFrame'),
      endFrame: requireJsonInt(json, 'endFrame'),
      startMs: requireJsonInt(json, 'startMs'),
      endMs: requireJsonInt(json, 'endMs'),
      entryCutKind: rawKind == null ? null : SceneCutKind.fromJson(rawKind),
      averageSceneScore: requireJsonFinite(json, 'averageSceneScore'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DetectedShotSegment &&
      other.shotIndex == shotIndex &&
      other.shotId == shotId &&
      other.startFrame == startFrame &&
      other.endFrame == endFrame &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.durationMs == durationMs &&
      other.entryCutKind == entryCutKind &&
      other.averageSceneScore == averageSceneScore;

  @override
  int get hashCode => Object.hash(
    shotIndex,
    shotId,
    startFrame,
    endFrame,
    startMs,
    endMs,
    durationMs,
    entryCutKind,
    averageSceneScore,
  );

  @override
  String toString() =>
      'DetectedShotSegment($shotId [$startMs, $endMs), '
      'entry: ${entryCutKind?.id ?? 'timelineStart'})';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// One NLE timeline split produced by an accepted cut.
final class NleClipSplitAction {
  NleClipSplitAction({
    required int cutTimestampMs,
    required int cutFrameIndex,
    required this.leftClipRangeMs,
    required this.rightClipRangeMs,
    required int splitOrder,
    required this.cutKind,
  }) : cutTimestampMs = _nonNegative(cutTimestampMs, 'cutTimestampMs'),
       cutFrameIndex = _nonNegative(cutFrameIndex, 'cutFrameIndex'),
       splitOrder = _nonNegative(splitOrder, 'splitOrder') {
    if (leftClipRangeMs.endMs != this.cutTimestampMs) {
      throw ArgumentError.value(
        leftClipRangeMs.endMs,
        'leftClipRangeMs.endMs',
        'must equal cutTimestampMs ($cutTimestampMs)',
      );
    }
    if (rightClipRangeMs.startMs != this.cutTimestampMs) {
      throw ArgumentError.value(
        rightClipRangeMs.startMs,
        'rightClipRangeMs.startMs',
        'must equal cutTimestampMs ($cutTimestampMs)',
      );
    }
  }

  static const jsonKeys = <String>[
    'cutFrameIndex',
    'cutKind',
    'cutTimestampMs',
    'leftClipRangeMs',
    'rightClipRangeMs',
    'splitOrder',
  ];

  final int cutTimestampMs;
  final int cutFrameIndex;
  final ClipRangeMs leftClipRangeMs;
  final ClipRangeMs rightClipRangeMs;
  final int splitOrder;
  final SceneCutKind cutKind;

  Map<String, Object?> toJson() => {
    'cutFrameIndex': cutFrameIndex,
    'cutKind': cutKind.id,
    'cutTimestampMs': cutTimestampMs,
    'leftClipRangeMs': leftClipRangeMs.toJson(),
    'rightClipRangeMs': rightClipRangeMs.toJson(),
    'splitOrder': splitOrder,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory NleClipSplitAction.fromJson(Map<String, Object?> json) =>
      NleClipSplitAction(
        cutTimestampMs: requireJsonInt(json, 'cutTimestampMs'),
        cutFrameIndex: requireJsonInt(json, 'cutFrameIndex'),
        leftClipRangeMs: ClipRangeMs.fromJson(
          requireJsonMap(json, 'leftClipRangeMs'),
        ),
        rightClipRangeMs: ClipRangeMs.fromJson(
          requireJsonMap(json, 'rightClipRangeMs'),
        ),
        splitOrder: requireJsonInt(json, 'splitOrder'),
        cutKind: SceneCutKind.fromJson(json['cutKind']),
      );

  @override
  bool operator ==(Object other) =>
      other is NleClipSplitAction &&
      other.cutTimestampMs == cutTimestampMs &&
      other.cutFrameIndex == cutFrameIndex &&
      other.leftClipRangeMs == leftClipRangeMs &&
      other.rightClipRangeMs == rightClipRangeMs &&
      other.splitOrder == splitOrder &&
      other.cutKind == cutKind;

  @override
  int get hashCode => Object.hash(
    cutTimestampMs,
    cutFrameIndex,
    leftClipRangeMs,
    rightClipRangeMs,
    splitOrder,
    cutKind,
  );

  @override
  String toString() =>
      'NleClipSplitAction(#$splitOrder ${cutKind.id} @ $cutTimestampMs)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// Deterministic FFmpeg command plan for one shot slice.
final class FfmpegShotSliceCommand {
  FfmpegShotSliceCommand({
    required String shotId,
    required int shotIndex,
    required String startSec,
    required String durationSec,
    required String endSec,
    required String outputFilename,
    required List<String> args,
  }) : shotId = requireNonEmptyString(shotId, 'shotId'),
       shotIndex = _nonNegative(shotIndex, 'shotIndex'),
       startSec = _seconds(startSec, 'startSec'),
       durationSec = _seconds(durationSec, 'durationSec'),
       endSec = _seconds(endSec, 'endSec'),
       outputFilename = requireNonEmptyString(outputFilename, 'outputFilename'),
       args = unmodifiableList(args) {
    if (this.args.isEmpty) {
      throw ArgumentError.value(this.args, 'args', 'must not be empty');
    }
  }

  /// Placeholder path substituted by the caller for the source media.
  static const inputPlaceholder = 'INPUT';

  static const jsonKeys = <String>[
    'args',
    'durationSec',
    'endSec',
    'outputFilename',
    'shotId',
    'shotIndex',
    'startSec',
  ];

  final String shotId;
  final int shotIndex;

  /// Start time as a fixed 3-decimal-place second string (`2.000`).
  final String startSec;

  /// Duration as a fixed 3-decimal-place second string.
  final String durationSec;

  /// End time as a fixed 3-decimal-place second string.
  final String endSec;

  /// Output file name such as `shot_001.mp4`.
  final String outputFilename;

  /// Full FFmpeg argument list (not including the `ffmpeg` binary).
  /// The source path is [inputPlaceholder] and must be substituted by
  /// the caller.
  final List<String> args;

  Map<String, Object?> toJson() => {
    'args': List<String>.from(args),
    'durationSec': durationSec,
    'endSec': endSec,
    'outputFilename': outputFilename,
    'shotId': shotId,
    'shotIndex': shotIndex,
    'startSec': startSec,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FfmpegShotSliceCommand.fromJson(Map<String, Object?> json) =>
      FfmpegShotSliceCommand(
        shotId: requireJsonString(json, 'shotId'),
        shotIndex: requireJsonInt(json, 'shotIndex'),
        startSec: requireJsonString(json, 'startSec'),
        durationSec: requireJsonString(json, 'durationSec'),
        endSec: requireJsonString(json, 'endSec'),
        outputFilename: requireJsonString(json, 'outputFilename'),
        args: requireJsonStringList(json, 'args'),
      );

  @override
  bool operator ==(Object other) =>
      other is FfmpegShotSliceCommand &&
      other.shotId == shotId &&
      other.shotIndex == shotIndex &&
      other.startSec == startSec &&
      other.durationSec == durationSec &&
      other.endSec == endSec &&
      other.outputFilename == outputFilename &&
      listEquals(other.args, args);

  @override
  int get hashCode => Object.hash(
    shotId,
    shotIndex,
    startSec,
    durationSec,
    endSec,
    outputFilename,
    Object.hashAll(args),
  );

  @override
  String toString() =>
      'FfmpegShotSliceCommand($shotId $startSec+$durationSec -> '
      '$outputFilename)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static final _secondsPattern = RegExp(r'^\d+\.\d{3}$');

  static String _seconds(String value, String name) {
    requireNonEmptyString(value, name);
    if (!_secondsPattern.hasMatch(value)) {
      throw ArgumentError.value(
        value,
        name,
        'must be a second string with exactly 3 decimal places (e.g. 2.000)',
      );
    }
    return value;
  }
}

/// Build a 3-digit (or wider) `shot_00N` identifier from a 0-based index.
String shotIdForIndex(int shotIndex) {
  requireNonNegativeInt(shotIndex, 'shotIndex');
  final ordinal = shotIndex + 1;
  return 'shot_${ordinal.toString().padLeft(3, '0')}';
}

/// Build the deterministic FFmpeg argument list for one shot slice.
///
/// `-ss` is placed after `-i` so the seek is frame-accurate. The
/// source path is [FfmpegShotSliceCommand.inputPlaceholder].
List<String> buildFfmpegSliceArgs({
  required String startSec,
  required String durationSec,
  required String outputFilename,
}) {
  return unmodifiableList([
    '-hide_banner',
    '-loglevel',
    'error',
    '-y',
    '-i',
    FfmpegShotSliceCommand.inputPlaceholder,
    '-ss',
    startSec,
    '-t',
    durationSec,
    '-c:v',
    'libx264',
    '-preset',
    'ultrafast',
    '-pix_fmt',
    'yuv420p',
    '-c:a',
    'aac',
    '-ar',
    '48000',
    '-ac',
    '2',
    outputFilename,
  ]);
}
