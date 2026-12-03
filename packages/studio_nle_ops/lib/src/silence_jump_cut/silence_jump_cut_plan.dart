/// Deterministic silence jump-cut plan, statistics, and FFmpeg
/// filter-graph / argument compiler output. Web-safe: no dart:io.
library;

import 'jump_cut_json.dart';
import 'jump_cut_models.dart';
import 'jump_cut_time_mapping.dart';
import 'silence_jump_cut_config.dart';

/// Compiled result of [SilenceJumpCutPlanner]: retained / removed
/// intervals, compact-timeline statistics, and deterministic FFmpeg
/// 7.1.5 `trim` / `atrim` / `afade` / `concat` graphs.
final class SilenceJumpCutPlan {
  SilenceJumpCutPlan({
    required this.config,
    required double sourceDurationMs,
    required List<RetainedClipSegment> retainedSegments,
    required List<RemovedRange> removedRanges,
    required this.filterGraph,
    required this.audioFilterGraph,
  }) : sourceDurationMs = _validateSource(sourceDurationMs),
       retainedSegments = unmodifiableList(retainedSegments),
       removedRanges = unmodifiableList(removedRanges),
       outputDurationMs = _outputDuration(retainedSegments),
       mapping = JumpCutTimeMapping(
         sourceDurationMs: _validateSource(sourceDurationMs),
         outputDurationMs: _outputDuration(retainedSegments),
         retainedSegments: retainedSegments,
       ) {
    _validateRemoved(this.sourceDurationMs, this.removedRanges);
  }

  static const jsonKeys = <String>[
    'config',
    'sourceDurationMs',
    'outputDurationMs',
    'savedDurationMs',
    'compressionRatio',
    'timeSavedPercent',
    'retainedSegments',
    'removedRanges',
    'filterGraph',
    'audioFilterGraph',
  ];

  final SilenceJumpCutConfig config;
  final double sourceDurationMs;
  final double outputDurationMs;
  final List<RetainedClipSegment> retainedSegments;
  final List<RemovedRange> removedRanges;
  final JumpCutTimeMapping mapping;

  /// A/V FFmpeg `-filter_complex` graph ending in `[vout][aout]`.
  /// Empty when no segment was retained.
  final String filterGraph;

  /// Audio-only FFmpeg `-filter_complex` graph ending in `[aout]`.
  /// Empty when no segment was retained.
  final String audioFilterGraph;

  double get savedDurationMs =>
      canonicalDouble(sourceDurationMs - outputDurationMs, 'savedDurationMs');

  /// `output / source` duration ratio.
  double get compressionRatio => sourceDurationMs == 0
      ? 0
      : canonicalDouble(
          outputDurationMs / sourceDurationMs,
          'compressionRatio',
        );

  /// Percent of source duration that was removed.
  double get timeSavedPercent => sourceDurationMs == 0
      ? 0
      : canonicalDouble(
          (savedDurationMs / sourceDurationMs) * 100.0,
          'timeSavedPercent',
        );

  static double _validateSource(double value) {
    requirePositive(value, 'sourceDurationMs');
    return canonicalDouble(value, 'sourceDurationMs');
  }

  static double _outputDuration(List<RetainedClipSegment> segments) {
    if (segments.isEmpty) return 0;
    return segments.last.outputEndMs;
  }

  static void _validateRemoved(
    double sourceDurationMs,
    List<RemovedRange> removed,
  ) {
    RemovedRange? previous;
    for (var i = 0; i < removed.length; i++) {
      final range = removed[i];
      if (range.endMs > sourceDurationMs + 1e-9) {
        throw ArgumentError.value(
          range.endMs,
          'removedRanges[$i].endMs',
          'must be <= sourceDurationMs ($sourceDurationMs)',
        );
      }
      if (previous != null && range.startMs < previous.endMs) {
        throw ArgumentError.value(
          range.startMs,
          'removedRanges[$i].startMs',
          'overlaps the previous removed range',
        );
      }
      previous = range;
    }
  }

  /// Deterministic FFmpeg 7.1.5 argument list for an A/V jump-cut
  /// render. Paths are inserted as supplied; the filter graph is the
  /// compiled [filterGraph].
  List<String> buildFfmpegArgs(String inputPath, String outputPath) {
    if (retainedSegments.isEmpty || filterGraph.isEmpty) {
      throw StateError(
        'cannot build FFmpeg arguments for an empty jump-cut plan',
      );
    }
    if (inputPath.isEmpty) {
      throw ArgumentError.value(inputPath, 'inputPath', 'must not be empty');
    }
    if (outputPath.isEmpty) {
      throw ArgumentError.value(outputPath, 'outputPath', 'must not be empty');
    }
    return unmodifiableList([
      '-y',
      '-hide_banner',
      '-i',
      inputPath,
      '-filter_complex',
      filterGraph,
      '-map',
      '[vout]',
      '-map',
      '[aout]',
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
      outputPath,
    ]);
  }

  /// Deterministic FFmpeg argument list for an audio-only concat.
  List<String> buildAudioOnlyFfmpegArgs(String inputPath, String outputPath) {
    if (retainedSegments.isEmpty || audioFilterGraph.isEmpty) {
      throw StateError(
        'cannot build audio-only FFmpeg arguments for an empty jump-cut plan',
      );
    }
    if (inputPath.isEmpty) {
      throw ArgumentError.value(inputPath, 'inputPath', 'must not be empty');
    }
    if (outputPath.isEmpty) {
      throw ArgumentError.value(outputPath, 'outputPath', 'must not be empty');
    }
    return unmodifiableList([
      '-y',
      '-hide_banner',
      '-i',
      inputPath,
      '-filter_complex',
      audioFilterGraph,
      '-map',
      '[aout]',
      '-c:a',
      'aac',
      '-ar',
      '48000',
      '-ac',
      '2',
      outputPath,
    ]);
  }

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'sourceDurationMs': sourceDurationMs,
    'outputDurationMs': outputDurationMs,
    'savedDurationMs': savedDurationMs,
    'compressionRatio': compressionRatio,
    'timeSavedPercent': timeSavedPercent,
    'retainedSegments': [
      for (final segment in retainedSegments) segment.toJson(),
    ],
    'removedRanges': [for (final range in removedRanges) range.toJson()],
    'filterGraph': filterGraph,
    'audioFilterGraph': audioFilterGraph,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SilenceJumpCutPlan.fromJson(Map<String, Object?> json) {
    final rawSegments = requireJsonList(json, 'retainedSegments');
    final rawRemoved = requireJsonList(json, 'removedRanges');
    final plan = SilenceJumpCutPlan(
      config: SilenceJumpCutConfig.fromJson(requireJsonMap(json, 'config')),
      sourceDurationMs: requireJsonFinite(json, 'sourceDurationMs'),
      retainedSegments: [
        for (var i = 0; i < rawSegments.length; i++)
          RetainedClipSegment.fromJson(
            asJsonMap(rawSegments[i], 'retainedSegments[$i]'),
          ),
      ],
      removedRanges: [
        for (var i = 0; i < rawRemoved.length; i++)
          RemovedRange.fromJson(asJsonMap(rawRemoved[i], 'removedRanges[$i]')),
      ],
      filterGraph: requireJsonString(json, 'filterGraph'),
      audioFilterGraph: requireJsonString(json, 'audioFilterGraph'),
    );
    _assertStat(json, 'outputDurationMs', plan.outputDurationMs);
    _assertStat(json, 'savedDurationMs', plan.savedDurationMs);
    _assertStat(json, 'compressionRatio', plan.compressionRatio);
    _assertStat(json, 'timeSavedPercent', plan.timeSavedPercent);
    return plan;
  }

  static void _assertStat(
    Map<String, Object?> json,
    String key,
    double expected,
  ) {
    if (!json.containsKey(key)) return;
    final value = requireJsonFinite(json, key);
    if ((value - expected).abs() > 1e-9) {
      throw ArgumentError.value(
        value,
        key,
        'does not match recomputed value $expected',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SilenceJumpCutPlan &&
      other.config == config &&
      other.sourceDurationMs == sourceDurationMs &&
      other.outputDurationMs == outputDurationMs &&
      listEquals(other.retainedSegments, retainedSegments) &&
      listEquals(other.removedRanges, removedRanges) &&
      other.filterGraph == filterGraph &&
      other.audioFilterGraph == audioFilterGraph;

  @override
  int get hashCode => Object.hash(
    config,
    sourceDurationMs,
    outputDurationMs,
    Object.hashAll(retainedSegments),
    Object.hashAll(removedRanges),
    filterGraph,
    audioFilterGraph,
  );
}
