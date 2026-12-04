/// Immutable B-roll insert plan and the FFmpeg overlay / trim graph
/// compiler. Web-safe: no dart:io.
library;

import 'broll_insert_config.dart';
import 'broll_insert_json.dart';
import 'broll_insert_models.dart';

/// Compiled result of [BrollInsertPlanner]: accepted V2 placements in
/// timeline order, coverage statistics, suppressed matches, and a
/// deterministic FFmpeg overlay command plan.
final class BrollInsertPlan {
  BrollInsertPlan({
    required this.config,
    required int sourceDurationMs,
    required List<BrollInsertPlacement> inserts,
    required this.coverage,
    required List<SuppressedBrollCandidate> suppressed,
    FfmpegOverlayFilterGraph? ffmpegOverlay,
  }) : sourceDurationMs = _positive(sourceDurationMs, 'sourceDurationMs'),
       fps = config.fps,
       inserts = unmodifiableList(inserts),
       suppressed = unmodifiableList(suppressed),
       ffmpegOverlay =
           ffmpegOverlay ??
           compileFfmpegOverlayFilterGraph(
             sourceDurationMs: sourceDurationMs,
             inserts: inserts,
           ) {
    _validate(
      config: config,
      sourceDurationMs: this.sourceDurationMs,
      inserts: this.inserts,
      coverage: coverage,
      suppressed: this.suppressed,
      ffmpegOverlay: this.ffmpegOverlay,
    );
  }

  static const jsonKeys = <String>[
    'config',
    'coverage',
    'ffmpegOverlay',
    'fps',
    'inserts',
    'sourceDurationMs',
    'suppressed',
  ];

  final BrollInsertConfig config;
  final int sourceDurationMs;
  final double fps;
  final List<BrollInsertPlacement> inserts;
  final BrollCoverageStats coverage;
  final List<SuppressedBrollCandidate> suppressed;
  final FfmpegOverlayFilterGraph ffmpegOverlay;

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'coverage': coverage.toJson(),
    'ffmpegOverlay': ffmpegOverlay.toJson(),
    'fps': canonicalDouble(fps, 'fps'),
    'inserts': [for (final insert in inserts) insert.toJson()],
    'sourceDurationMs': sourceDurationMs,
    'suppressed': [for (final item in suppressed) item.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory BrollInsertPlan.fromJson(Map<String, Object?> json) => BrollInsertPlan(
    config: BrollInsertConfig.fromJson(requireJsonMap(json, 'config')),
    sourceDurationMs: requireJsonInt(json, 'sourceDurationMs'),
    inserts: [
      for (final item in requireJsonList(json, 'inserts'))
        BrollInsertPlacement.fromJson(asJsonMap(item, 'inserts[]')),
    ],
    coverage: BrollCoverageStats.fromJson(requireJsonMap(json, 'coverage')),
    suppressed: [
      for (final item in requireJsonList(json, 'suppressed'))
        SuppressedBrollCandidate.fromJson(asJsonMap(item, 'suppressed[]')),
    ],
    ffmpegOverlay: FfmpegOverlayFilterGraph.fromJson(
      requireJsonMap(json, 'ffmpegOverlay'),
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is BrollInsertPlan &&
      other.config == config &&
      other.sourceDurationMs == sourceDurationMs &&
      other.fps == fps &&
      listEquals(other.inserts, inserts) &&
      other.coverage == coverage &&
      listEquals(other.suppressed, suppressed) &&
      other.ffmpegOverlay == ffmpegOverlay;

  @override
  int get hashCode => Object.hash(
    config,
    sourceDurationMs,
    fps,
    Object.hashAll(inserts),
    coverage,
    Object.hashAll(suppressed),
    ffmpegOverlay,
  );

  @override
  String toString() =>
      'BrollInsertPlan(${inserts.length} inserts, '
      '${suppressed.length} suppressed, ${coverage.coverageRatio} coverage)';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }

  static void _validate({
    required BrollInsertConfig config,
    required int sourceDurationMs,
    required List<BrollInsertPlacement> inserts,
    required BrollCoverageStats coverage,
    required List<SuppressedBrollCandidate> suppressed,
    required FfmpegOverlayFilterGraph ffmpegOverlay,
  }) {
    var previousEnd = -1;
    var insertedDuration = 0;
    final cueIds = <String>{};
    final clipIds = <String>{};
    for (var i = 0; i < inserts.length; i++) {
      final insert = inserts[i];
      if (insert.insertIndex != i) {
        throw ArgumentError.value(
          insert.insertIndex,
          'inserts[$i].insertIndex',
          'must equal $i',
        );
      }
      if (insert.insertId != insertIdForIndex(i)) {
        throw ArgumentError.value(
          insert.insertId,
          'inserts[$i].insertId',
          'must equal ${insertIdForIndex(i)}',
        );
      }
      if (insert.videoEndMs > sourceDurationMs) {
        throw ArgumentError.value(
          insert.videoEndMs,
          'inserts[$i].videoEndMs',
          'must be <= sourceDurationMs ($sourceDurationMs)',
        );
      }
      if (insert.audioEndMs > sourceDurationMs) {
        throw ArgumentError.value(
          insert.audioEndMs,
          'inserts[$i].audioEndMs',
          'must be <= sourceDurationMs ($sourceDurationMs)',
        );
      }
      if (insert.videoStartMs < config.hookProtectMs) {
        throw ArgumentError.value(
          insert.videoStartMs,
          'inserts[$i].videoStartMs',
          'must be >= hookProtectMs (${config.hookProtectMs})',
        );
      }
      if (i > 0 && insert.videoStartMs <= previousEnd) {
        throw ArgumentError.value(
          insert.videoStartMs,
          'inserts[$i].videoStartMs',
          'must be strictly after the previous insert end ($previousEnd)',
        );
      }
      if (i > 0 && insert.videoStartMs - previousEnd < config.minGapMs) {
        throw ArgumentError.value(
          insert.videoStartMs,
          'inserts[$i].videoStartMs',
          'must leave at least minGapMs (${config.minGapMs}) after $previousEnd',
        );
      }
      previousEnd = insert.videoEndMs;
      insertedDuration += insert.durationMs;
      cueIds.add(insert.cueId);
      clipIds.add(insert.clipId);
    }
    final expectedRatio = sourceDurationMs == 0
        ? 0.0
        : canonicalDouble(
            insertedDuration / sourceDurationMs,
            'coverageRatio',
          );
    final cappedRatio = expectedRatio > 1
        ? 1.0
        : (expectedRatio < 0 ? 0.0 : expectedRatio);
    if (coverage.sourceDurationMs != sourceDurationMs ||
        coverage.insertCount != inserts.length ||
        coverage.insertedDurationMs != insertedDuration ||
        coverage.coverageRatio != cappedRatio ||
        coverage.cuesCovered != cueIds.length ||
        coverage.uniqueClipsUsed != clipIds.length ||
        coverage.suppressedCount != suppressed.length) {
      throw ArgumentError.value(
        coverage,
        'coverage',
        'does not match the accepted insert list',
      );
    }
    if (coverage.coverageRatio > config.maxCoverageRatio) {
      throw ArgumentError.value(
        coverage.coverageRatio,
        'coverage.coverageRatio',
        'must be <= maxCoverageRatio (${config.maxCoverageRatio})',
      );
    }
    final expectedGraph = compileFfmpegOverlayFilterGraph(
      sourceDurationMs: sourceDurationMs,
      inserts: inserts,
    );
    if (ffmpegOverlay != expectedGraph) {
      throw ArgumentError.value(
        ffmpegOverlay.filterComplex,
        'ffmpegOverlay',
        'does not match the deterministic overlay/trim graph',
      );
    }
  }
}

/// Compile the deterministic FFmpeg overlay / trim graph for [inserts].
///
/// Input `0` is the base / A-roll. Subsequent inputs are the distinct
/// used clips, sorted by `clipId`. Each B-roll is `trim`med to its
/// source in/out, delayed with `setpts=PTS-STARTPTS+START/TB`, and
/// composited with `overlay=enable='between(t,START,END)'`.
///
/// Audio is mixed with `adelay` / `amix` when any placement has a
/// non-zero J- or L-cut; otherwise the base audio is passed through
/// with `anull`. An empty insert list yields a base-track passthrough
/// graph (`copy` / `anull`).
FfmpegOverlayFilterGraph compileFfmpegOverlayFilterGraph({
  required int sourceDurationMs,
  required List<BrollInsertPlacement> inserts,
  String outputFilename = FfmpegOverlayFilterGraph.defaultOutputFilename,
}) {
  requirePositiveInt(sourceDurationMs, 'sourceDurationMs');
  final usedClipIds = <String>[];
  final seen = <String>{};
  for (final insert in inserts) {
    if (seen.add(insert.clipId)) {
      usedClipIds.add(insert.clipId);
    }
  }
  usedClipIds.sort();

  final inputs = <FfmpegOverlayInput>[
    FfmpegOverlayInput(
      label: 'base',
      pathPlaceholder: FfmpegOverlayInput.basePlaceholder,
    ),
    for (final clipId in usedClipIds)
      FfmpegOverlayInput(
        label: clipId,
        pathPlaceholder: FfmpegOverlayInput.clipPlaceholder(clipId),
        clipId: clipId,
      ),
  ];

  final inputIndexByClip = <String, int>{
    for (var i = 0; i < usedClipIds.length; i++) usedClipIds[i]: i + 1,
  };

  final needsAudioMix = [
    for (final insert in inserts)
      if (insert.jCutLeadMs > 0 || insert.lCutTrailMs > 0) insert,
  ].isNotEmpty;

  final parts = <String>[];
  if (inserts.isEmpty) {
    parts.add('[0:v]copy[vout]');
    parts.add('[0:a]anull[aout]');
  } else {
    for (var i = 0; i < inserts.length; i++) {
      final insert = inserts[i];
      final inputIndex = inputIndexByClip[insert.clipId]!;
      final trimStart = formatTrimSeconds(insert.sourceInMs);
      final trimEnd = formatTrimSeconds(insert.sourceOutMs);
      final videoStart = formatTrimSeconds(insert.videoStartMs);
      parts.add(
        '[$inputIndex:v]trim=start=$trimStart:end=$trimEnd,'
        'setpts=PTS-STARTPTS+$videoStart/TB[b$i]',
      );
    }
    var lastVideo = '0:v';
    for (var i = 0; i < inserts.length; i++) {
      final insert = inserts[i];
      final start = formatTrimSeconds(insert.videoStartMs);
      final end = formatTrimSeconds(insert.videoEndMs);
      final outLabel = i == inserts.length - 1 ? 'vout' : 'v$i';
      parts.add(
        '[$lastVideo][b$i]overlay=enable=\'between(t,$start,$end)\'[$outLabel]',
      );
      lastVideo = 'v$i';
    }
    if (needsAudioMix) {
      final mixInputs = StringBuffer('[0:a]');
      for (var i = 0; i < inserts.length; i++) {
        final insert = inserts[i];
        final inputIndex = inputIndexByClip[insert.clipId]!;
        final audioDuration = insert.audioEndMs - insert.audioStartMs;
        final trimStart = formatTrimSeconds(insert.sourceInMs);
        final trimEnd = formatTrimSeconds(insert.sourceInMs + audioDuration);
        final delay = insert.audioStartMs;
        parts.add(
          '[$inputIndex:a]atrim=start=$trimStart:end=$trimEnd,'
          'asetpts=PTS-STARTPTS,adelay=$delay|$delay[a$i]',
        );
        mixInputs.write('[a$i]');
      }
      final inputCount = inserts.length + 1;
      parts.add(
        '${mixInputs}amix=inputs=$inputCount:duration=first:'
        'dropout_transition=0[aout]',
      );
    } else {
      parts.add('[0:a]anull[aout]');
    }
  }

  final filterComplex = parts.join(';');
  final durationSec = formatTrimSeconds(sourceDurationMs);
  final args = <String>[
    '-hide_banner',
    '-loglevel',
    'error',
    '-y',
    for (final input in inputs) ...['-i', input.pathPlaceholder],
    '-filter_complex',
    filterComplex,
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
    '-t',
    durationSec,
    outputFilename,
  ];

  return FfmpegOverlayFilterGraph(
    filterComplex: filterComplex,
    args: unmodifiableList(args),
    inputs: inputs,
    outputFilename: outputFilename,
  );
}

/// Build coverage statistics from the accepted [inserts] and
/// [suppressed] lists.
BrollCoverageStats buildBrollCoverageStats({
  required int sourceDurationMs,
  required int hookProtectedMs,
  required int cuesTotal,
  required List<BrollInsertPlacement> inserts,
  required List<SuppressedBrollCandidate> suppressed,
}) {
  var insertedDuration = 0;
  final cueIds = <String>{};
  final clipIds = <String>{};
  for (final insert in inserts) {
    insertedDuration += insert.durationMs;
    cueIds.add(insert.cueId);
    clipIds.add(insert.clipId);
  }
  final rawRatio = sourceDurationMs <= 0
      ? 0.0
      : insertedDuration / sourceDurationMs;
  var ratio = canonicalDouble(rawRatio, 'coverageRatio');
  if (ratio < 0) ratio = 0;
  if (ratio > 1) ratio = 1;
  return BrollCoverageStats(
    sourceDurationMs: sourceDurationMs,
    insertCount: inserts.length,
    insertedDurationMs: insertedDuration,
    coverageRatio: ratio,
    cuesCovered: cueIds.length,
    cuesTotal: cuesTotal,
    uniqueClipsUsed: clipIds.length,
    hookProtectedMs: hookProtectedMs,
    suppressedCount: suppressed.length,
  );
}
