/// Immutable output of [SceneCutDetectorPlanner].
///
/// Named [SceneCutDetectorPlan] to avoid a barrel clash with the
/// earlier [SceneCutSplitPlan] exported from `src/scene_detect/`.
/// Web-safe: no dart:io.
library;

import 'scene_cut_config.dart';
import 'scene_cut_models.dart';
import 'scene_cut_split_json.dart';

/// Complete, immutable scene-cut detection and shot-split plan.
final class SceneCutDetectorPlan {
  SceneCutDetectorPlan({
    required this.config,
    required int sourceDurationMs,
    required int frameCount,
    required double fps,
    required List<DetectedSceneCut> cuts,
    required List<SuppressedCutCandidate> suppressedCandidates,
    required List<DetectedShotSegment> shots,
    required List<NleClipSplitAction> nleSplitActions,
    required List<FfmpegShotSliceCommand> ffmpegSliceCommands,
  }) : sourceDurationMs = _positive(sourceDurationMs, 'sourceDurationMs'),
       frameCount = _positive(frameCount, 'frameCount'),
       fps = canonicalizeFps(fps),
       cuts = unmodifiableList(cuts),
       suppressedCandidates = unmodifiableList(suppressedCandidates),
       shots = unmodifiableList(shots),
       nleSplitActions = unmodifiableList(nleSplitActions),
       ffmpegSliceCommands = unmodifiableList(ffmpegSliceCommands) {
    if (this.fps != config.fps) {
      throw ArgumentError.value(
        this.fps,
        'fps',
        'must match config.fps (${config.fps})',
      );
    }
    _assertCoverage();
  }

  static const jsonKeys = <String>[
    'config',
    'cuts',
    'ffmpegSliceCommands',
    'fps',
    'frameCount',
    'nleSplitActions',
    'shots',
    'sourceDurationMs',
    'suppressedCandidates',
  ];

  /// Sensitivity / alignment configuration used to produce this plan.
  final SceneCutConfig config;

  /// Source media duration in milliseconds.
  final int sourceDurationMs;

  /// Number of frames covering `[0, sourceDurationMs]` at [fps].
  final int frameCount;

  /// Frame rate (mirrors [config.fps]).
  final double fps;

  /// Accepted, frame-aligned cuts in chronological order.
  final List<DetectedSceneCut> cuts;

  /// Candidates that were considered and then suppressed, in
  /// chronological order.
  final List<SuppressedCutCandidate> suppressedCandidates;

  /// Shot table. Always covers `[0, sourceDurationMs]` seamlessly, and
  /// `shots.length == cuts.length + 1`.
  final List<DetectedShotSegment> shots;

  /// NLE split actions, one per accepted cut.
  final List<NleClipSplitAction> nleSplitActions;

  /// Deterministic FFmpeg slice commands, one per shot.
  final List<FfmpegShotSliceCommand> ffmpegSliceCommands;

  void _assertCoverage() {
    if (shots.isEmpty) {
      throw ArgumentError('A shot-split plan must contain at least one shot');
    }
    if (shots.length != cuts.length + 1) {
      throw ArgumentError(
        'shots.length (${shots.length}) must equal cuts.length + 1 '
        '(${cuts.length + 1})',
      );
    }
    if (nleSplitActions.length != cuts.length) {
      throw ArgumentError(
        'nleSplitActions.length (${nleSplitActions.length}) must equal '
        'cuts.length (${cuts.length})',
      );
    }
    if (ffmpegSliceCommands.length != shots.length) {
      throw ArgumentError(
        'ffmpegSliceCommands.length (${ffmpegSliceCommands.length}) '
        'must equal shots.length (${shots.length})',
      );
    }
    if (shots.first.startMs != 0 || shots.last.endMs != sourceDurationMs) {
      throw ArgumentError(
        'Shots must cover [0, sourceDurationMs] exactly '
        '(first.startMs=${shots.first.startMs}, '
        'last.endMs=${shots.last.endMs}, '
        'sourceDurationMs=$sourceDurationMs)',
      );
    }
    if (shots.first.startFrame != 0 || shots.last.endFrame != frameCount) {
      throw ArgumentError(
        'Shots must cover frames [0, frameCount) exactly '
        '(first.startFrame=${shots.first.startFrame}, '
        'last.endFrame=${shots.last.endFrame}, frameCount=$frameCount)',
      );
    }
    for (var i = 0; i < cuts.length; i++) {
      final cut = cuts[i];
      if (cut.cutIndex != i) {
        throw ArgumentError('cuts[$i].cutIndex must equal $i');
      }
      if (i > 0 && cut.timestampMs < cuts[i - 1].timestampMs) {
        throw ArgumentError('cuts must be in chronological order');
      }
      if (cut.timestampMs <= 0 || cut.timestampMs >= sourceDurationMs) {
        throw ArgumentError(
          'cuts[$i].timestampMs must be in (0, sourceDurationMs)',
        );
      }
    }
    for (var i = 0; i < shots.length; i++) {
      final shot = shots[i];
      if (shot.shotIndex != i) {
        throw ArgumentError('shots[$i].shotIndex must equal $i');
      }
      if (i > 0 && shot.startMs != shots[i - 1].endMs) {
        throw ArgumentError('shots must be contiguous');
      }
      if (i > 0 && shot.startFrame != shots[i - 1].endFrame) {
        throw ArgumentError('shot frame ranges must be contiguous');
      }
      if (i > 0) {
        final cut = cuts[i - 1];
        if (shot.startMs != cut.timestampMs) {
          throw ArgumentError(
            'shots[$i].startMs must equal cuts[${i - 1}].timestampMs',
          );
        }
        if (shot.entryCutKind != cut.kind) {
          throw ArgumentError(
            'shots[$i].entryCutKind must equal cuts[${i - 1}].kind',
          );
        }
      }
      final command = ffmpegSliceCommands[i];
      if (command.shotIndex != i || command.shotId != shot.shotId) {
        throw ArgumentError('ffmpegSliceCommands[$i] must describe shots[$i]');
      }
    }
    for (var i = 0; i < nleSplitActions.length; i++) {
      final action = nleSplitActions[i];
      final cut = cuts[i];
      if (action.splitOrder != i) {
        throw ArgumentError('nleSplitActions[$i].splitOrder must equal $i');
      }
      if (action.cutTimestampMs != cut.timestampMs ||
          action.cutKind != cut.kind ||
          action.cutFrameIndex != cut.frameIndex) {
        throw ArgumentError('nleSplitActions[$i] must describe cuts[$i]');
      }
    }
    for (var i = 1; i < suppressedCandidates.length; i++) {
      final previous = suppressedCandidates[i - 1];
      final current = suppressedCandidates[i];
      if (current.timestampMs < previous.timestampMs) {
        throw ArgumentError(
          'suppressedCandidates must be in chronological order',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'cuts': [for (final cut in cuts) cut.toJson()],
    'ffmpegSliceCommands': [
      for (final command in ffmpegSliceCommands) command.toJson(),
    ],
    'fps': canonicalDouble(fps, 'fps'),
    'frameCount': frameCount,
    'nleSplitActions': [for (final action in nleSplitActions) action.toJson()],
    'shots': [for (final shot in shots) shot.toJson()],
    'sourceDurationMs': sourceDurationMs,
    'suppressedCandidates': [
      for (final candidate in suppressedCandidates) candidate.toJson(),
    ],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SceneCutDetectorPlan.fromJson(Map<String, Object?> json) {
    return SceneCutDetectorPlan(
      config: SceneCutConfig.fromJson(requireJsonMap(json, 'config')),
      sourceDurationMs: requireJsonInt(json, 'sourceDurationMs'),
      frameCount: requireJsonInt(json, 'frameCount'),
      fps: requireJsonFinite(json, 'fps'),
      cuts: [
        for (final item in requireJsonList(json, 'cuts'))
          DetectedSceneCut.fromJson(asJsonMap(item, 'cuts[]')),
      ],
      suppressedCandidates: [
        for (final item in requireJsonList(json, 'suppressedCandidates'))
          SuppressedCutCandidate.fromJson(
            asJsonMap(item, 'suppressedCandidates[]'),
          ),
      ],
      shots: [
        for (final item in requireJsonList(json, 'shots'))
          DetectedShotSegment.fromJson(asJsonMap(item, 'shots[]')),
      ],
      nleSplitActions: [
        for (final item in requireJsonList(json, 'nleSplitActions'))
          NleClipSplitAction.fromJson(asJsonMap(item, 'nleSplitActions[]')),
      ],
      ffmpegSliceCommands: [
        for (final item in requireJsonList(json, 'ffmpegSliceCommands'))
          FfmpegShotSliceCommand.fromJson(
            asJsonMap(item, 'ffmpegSliceCommands[]'),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SceneCutDetectorPlan &&
      other.config == config &&
      other.sourceDurationMs == sourceDurationMs &&
      other.frameCount == frameCount &&
      other.fps == fps &&
      listEquals(other.cuts, cuts) &&
      listEquals(other.suppressedCandidates, suppressedCandidates) &&
      listEquals(other.shots, shots) &&
      listEquals(other.nleSplitActions, nleSplitActions) &&
      listEquals(other.ffmpegSliceCommands, ffmpegSliceCommands);

  @override
  int get hashCode => Object.hash(
    config,
    sourceDurationMs,
    frameCount,
    fps,
    Object.hashAll(cuts),
    Object.hashAll(suppressedCandidates),
    Object.hashAll(shots),
    Object.hashAll(nleSplitActions),
    Object.hashAll(ffmpegSliceCommands),
  );

  @override
  String toString() =>
      'SceneCutDetectorPlan(duration: $sourceDurationMs, '
      'cuts: ${cuts.length}, shots: ${shots.length})';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }
}
