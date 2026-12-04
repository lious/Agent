/// Deterministic scene-cut detector and shot-split planner.
///
/// Named [SceneCutDetectorPlanner] to avoid a barrel clash with the
/// earlier [SceneCutSplitPlanner] exported from `src/scene_detect/`.
/// Web-safe: no dart:io.
library;

import 'scene_cut_config.dart';
import 'scene_cut_models.dart';
import 'scene_cut_split_json.dart';
import 'scene_cut_split_plan.dart';

/// Detects hard cuts and dissolves from a deterministic sequence of
/// [FrameChangeSample]s, suppresses flash-white / flash-black false
/// cuts and too-short shots, and compiles a [SceneCutDetectorPlan].
final class SceneCutDetectorPlanner {
  const SceneCutDetectorPlanner();

  /// Plan scene cuts and shot splits for [samples] against [config].
  ///
  /// [samples] must be strictly increasing in both `frameIndex` and
  /// `timestampMs`, and every timestamp must lie in
  /// `[0, sourceDurationMs]`. [sourceDurationMs] must be `> 0`.
  SceneCutDetectorPlan plan({
    required SceneCutConfig config,
    required int sourceDurationMs,
    required List<FrameChangeSample> samples,
  }) {
    requirePositiveInt(sourceDurationMs, 'sourceDurationMs');
    final validated = _validateSamples(samples, sourceDurationMs);
    final frameCount = _frameCount(
      sourceDurationMs: sourceDurationMs,
      fps: config.fps,
      samples: validated,
    );

    final flash = _suppressFlashes(config, validated);
    final detections = _detectCuts(
      config: config,
      samples: validated,
      flashSuppressed: flash.indices,
    );

    final suppressed = <SuppressedCutCandidate>[
      ...flash.candidates,
      ...detections.suppressed,
    ];

    final accepted = _enforceMinShotDuration(
      config: config,
      sourceDurationMs: sourceDurationMs,
      candidates: detections.candidates,
      suppressed: suppressed,
    );

    suppressed.sort(_compareSuppressed);

    final cuts = <DetectedSceneCut>[
      for (var i = 0; i < accepted.length; i++)
        _finalizeCut(accepted[i], cutIndex: i, config: config),
    ];

    final shots = _buildShots(
      config: config,
      sourceDurationMs: sourceDurationMs,
      frameCount: frameCount,
      cuts: cuts,
      samples: validated,
    );
    final nleSplitActions = _buildNleActions(cuts: cuts, shots: shots);
    final ffmpegSliceCommands = [
      for (final shot in shots) _buildSliceCommand(shot),
    ];

    return SceneCutDetectorPlan(
      config: config,
      sourceDurationMs: sourceDurationMs,
      frameCount: frameCount,
      fps: config.fps,
      cuts: cuts,
      suppressedCandidates: suppressed,
      shots: shots,
      nleSplitActions: nleSplitActions,
      ffmpegSliceCommands: ffmpegSliceCommands,
    );
  }
}

class _FlashResult {
  const _FlashResult({required this.indices, required this.candidates});

  final Set<int> indices;
  final List<SuppressedCutCandidate> candidates;
}

class _DetectionResult {
  const _DetectionResult({required this.candidates, required this.suppressed});

  final List<_CutDraft> candidates;
  final List<SuppressedCutCandidate> suppressed;
}

class _CutDraft {
  const _CutDraft({
    required this.frameIndex,
    required this.timestampMs,
    required this.rawTimestampMs,
    required this.kind,
    required this.score,
    required this.histogramDiff,
    required this.confidence,
    required this.dissolveSpanMs,
  });

  final int frameIndex;
  final int timestampMs;
  final int rawTimestampMs;
  final SceneCutKind kind;
  final double score;
  final double histogramDiff;
  final double confidence;
  final int dissolveSpanMs;
}

List<FrameChangeSample> _validateSamples(
  List<FrameChangeSample> samples,
  int sourceDurationMs,
) {
  if (samples.isEmpty) {
    throw ArgumentError.value(
      samples,
      'samples',
      'must contain at least one frame-change sample',
    );
  }
  for (var i = 0; i < samples.length; i++) {
    final sample = samples[i];
    if (sample.timestampMs > sourceDurationMs) {
      throw ArgumentError.value(
        sample.timestampMs,
        'samples[$i].timestampMs',
        'must be <= sourceDurationMs ($sourceDurationMs)',
      );
    }
    if (i == 0) continue;
    final previous = samples[i - 1];
    if (sample.frameIndex <= previous.frameIndex) {
      throw ArgumentError.value(
        sample.frameIndex,
        'samples[$i].frameIndex',
        'must be strictly increasing',
      );
    }
    if (sample.timestampMs <= previous.timestampMs) {
      throw ArgumentError.value(
        sample.timestampMs,
        'samples[$i].timestampMs',
        'must be strictly increasing',
      );
    }
  }
  return List<FrameChangeSample>.unmodifiable(samples);
}

int _frameCount({
  required int sourceDurationMs,
  required double fps,
  required List<FrameChangeSample> samples,
}) {
  final fromDuration = frameIndexAtMs(sourceDurationMs, fps);
  final fromSamples = samples.last.frameIndex + 1;
  return fromDuration > fromSamples ? fromDuration : fromSamples;
}

bool _isFlashWhite(SceneCutConfig config, FrameChangeSample sample) =>
    sample.lumaMean >= config.flashLumaHighThreshold;

bool _isFlashBlack(SceneCutConfig config, FrameChangeSample sample) =>
    sample.lumaMean <= config.flashLumaLowThreshold;

bool _isNormalLuma(SceneCutConfig config, FrameChangeSample sample) =>
    sample.lumaMean > config.flashLumaLowThreshold &&
    sample.lumaMean < config.flashLumaHighThreshold;

bool _isHardScore(SceneCutConfig config, FrameChangeSample sample) =>
    sample.sceneScore >= config.sceneScoreThreshold;

bool _isMidScore(SceneCutConfig config, FrameChangeSample sample) =>
    sample.sceneScore >= config.dissolveThreshold ||
    sample.histogramDiff >= config.dissolveThreshold;

_FlashResult _suppressFlashes(
  SceneCutConfig config,
  List<FrameChangeSample> samples,
) {
  final indices = <int>{};
  final candidates = <SuppressedCutCandidate>[];

  for (var i = 0; i < samples.length; i++) {
    final sample = samples[i];
    if (indices.contains(sample.frameIndex)) continue;
    if (!_isHardScore(config, sample)) continue;
    final isWhite = _isFlashWhite(config, sample);
    final isBlack = _isFlashBlack(config, sample);
    if (!isWhite && !isBlack) continue;

    final windowEnd = sample.timestampMs + config.flashDebounceWindowMs;
    var recoverIndex = -1;
    for (var j = i + 1; j < samples.length; j++) {
      if (samples[j].timestampMs > windowEnd) break;
      if (_isNormalLuma(config, samples[j])) {
        recoverIndex = j;
        break;
      }
    }
    if (recoverIndex < 0) continue;

    final reason = isWhite
        ? SuppressedCutReason.flashWhiteDebounce
        : SuppressedCutReason.flashBlackDebounce;
    for (var k = i; k <= recoverIndex; k++) {
      final pulse = samples[k];
      final shouldSuppress =
          k == i ||
          k == recoverIndex && _isHardScore(config, pulse) ||
          _isHardScore(config, pulse);
      if (!shouldSuppress) continue;
      if (!indices.add(pulse.frameIndex)) continue;
      candidates.add(
        SuppressedCutCandidate(
          frameIndex: pulse.frameIndex,
          timestampMs: pulse.timestampMs,
          score: pulse.sceneScore,
          reason: k == i
              ? reason
              : (_isFlashWhite(config, pulse)
                    ? SuppressedCutReason.flashWhiteDebounce
                    : (_isFlashBlack(config, pulse)
                          ? SuppressedCutReason.flashBlackDebounce
                          : reason)),
        ),
      );
    }
  }

  return _FlashResult(indices: indices, candidates: candidates);
}

_DetectionResult _detectCuts({
  required SceneCutConfig config,
  required List<FrameChangeSample> samples,
  required Set<int> flashSuppressed,
}) {
  final candidates = <_CutDraft>[];
  final suppressed = <SuppressedCutCandidate>[];
  var i = 0;
  while (i < samples.length) {
    final sample = samples[i];
    if (flashSuppressed.contains(sample.frameIndex) ||
        !_isMidScore(config, sample)) {
      i += 1;
      continue;
    }

    var j = i + 1;
    while (j < samples.length) {
      final next = samples[j];
      if (flashSuppressed.contains(next.frameIndex)) break;
      if (!_isMidScore(config, next)) break;
      j += 1;
    }

    final run = samples.sublist(i, j);
    final hardFrames = [
      for (final frame in run)
        if (_isHardScore(config, frame) &&
            !flashSuppressed.contains(frame.frameIndex))
          frame,
    ];

    if (hardFrames.isNotEmpty) {
      // Instantaneous spikes (or a short hard cluster) become hard cuts
      // at the peak frame. A long above-threshold ramp is still taken
      // at its peak rather than classified as a dissolve.
      final peak = _peakFrame(hardFrames);
      candidates.add(
        _draftCut(
          config: config,
          sample: peak,
          kind: SceneCutKind.hardCut,
          dissolveSpanMs: 0,
          run: hardFrames,
        ),
      );
    } else if (run.length >= config.dissolveMinFrames) {
      final peak = _peakFrame(run);
      final centroid = _energyCentroid(run);
      final rawTimestampMs = centroid ?? peak.timestampMs;
      final aligned = config.alignTimestampMs(rawTimestampMs);
      final snapped = _nearestSample(run, aligned);
      final spanMs = _dissolveSpanMs(config, run);
      candidates.add(
        _draftCut(
          config: config,
          sample: snapped,
          kind: SceneCutKind.dissolve,
          dissolveSpanMs: spanMs,
          run: run,
          rawTimestampMs: rawTimestampMs,
          timestampMs: aligned,
        ),
      );
    } else {
      final peak = _peakFrame(run);
      if (peak.sceneScore >= config.dissolveThreshold ||
          peak.histogramDiff >= config.dissolveThreshold) {
        suppressed.add(
          SuppressedCutCandidate(
            frameIndex: peak.frameIndex,
            timestampMs: peak.timestampMs,
            score: peak.sceneScore,
            reason: SuppressedCutReason.belowThreshold,
          ),
        );
      }
    }
    i = j;
  }

  return _DetectionResult(candidates: candidates, suppressed: suppressed);
}

FrameChangeSample _peakFrame(List<FrameChangeSample> run) {
  var peak = run.first;
  var peakEnergy = _energy(peak);
  for (var i = 1; i < run.length; i++) {
    final energy = _energy(run[i]);
    if (energy > peakEnergy) {
      peak = run[i];
      peakEnergy = energy;
    }
  }
  return peak;
}

double _energy(FrameChangeSample sample) {
  return sample.sceneScore >= sample.histogramDiff
      ? sample.sceneScore
      : sample.histogramDiff;
}

int? _energyCentroid(List<FrameChangeSample> run) {
  var energySum = 0.0;
  var weighted = 0.0;
  for (final sample in run) {
    final energy = _energy(sample);
    energySum += energy;
    weighted += energy * sample.timestampMs;
  }
  if (energySum <= 0 || !energySum.isFinite || !weighted.isFinite) {
    return null;
  }
  return (weighted / energySum).round();
}

FrameChangeSample _nearestSample(List<FrameChangeSample> run, int timestampMs) {
  var nearest = run.first;
  var best = (nearest.timestampMs - timestampMs).abs();
  for (var i = 1; i < run.length; i++) {
    final delta = (run[i].timestampMs - timestampMs).abs();
    if (delta < best) {
      nearest = run[i];
      best = delta;
    }
  }
  return nearest;
}

int _dissolveSpanMs(SceneCutConfig config, List<FrameChangeSample> run) {
  final frames = run.last.frameIndex - run.first.frameIndex + 1;
  if (frames <= 0) return 0;
  final spanMs = (frames / config.fps * 1000.0).round();
  return spanMs < 0 ? 0 : spanMs;
}

double _confidence(SceneCutConfig config, double score) {
  final floor = config.dissolveThreshold;
  if (score <= floor) return 0;
  if (floor >= 1) return 1;
  final value = (score - floor) / (1 - floor);
  if (value < 0) return 0;
  if (value > 1) return 1;
  return canonicalDouble(value, 'confidence');
}

_CutDraft _draftCut({
  required SceneCutConfig config,
  required FrameChangeSample sample,
  required SceneCutKind kind,
  required int dissolveSpanMs,
  required List<FrameChangeSample> run,
  int? rawTimestampMs,
  int? timestampMs,
}) {
  final raw = rawTimestampMs ?? sample.timestampMs;
  final aligned = timestampMs ?? config.alignTimestampMs(raw);
  final peak = _peakFrame(run);
  return _CutDraft(
    frameIndex: timestampMs == null
        ? sample.frameIndex
        : frameIndexAtMs(aligned, config.fps),
    timestampMs: aligned,
    rawTimestampMs: raw,
    kind: kind,
    score: peak.sceneScore,
    histogramDiff: peak.histogramDiff,
    confidence: _confidence(config, peak.sceneScore),
    dissolveSpanMs: kind == SceneCutKind.hardCut ? 0 : dissolveSpanMs,
  );
}

List<_CutDraft> _enforceMinShotDuration({
  required SceneCutConfig config,
  required int sourceDurationMs,
  required List<_CutDraft> candidates,
  required List<SuppressedCutCandidate> suppressed,
}) {
  final sorted = [...candidates]
    ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
  final accepted = <_CutDraft>[];

  void suppress(_CutDraft draft) {
    suppressed.add(
      SuppressedCutCandidate(
        frameIndex: draft.frameIndex,
        timestampMs: draft.timestampMs,
        score: draft.score,
        reason: SuppressedCutReason.tooShortShot,
      ),
    );
  }

  bool tooCloseToStart(_CutDraft draft) =>
      draft.timestampMs < config.minShotDurationMs || draft.timestampMs <= 0;

  bool tooCloseToEnd(_CutDraft draft) =>
      sourceDurationMs - draft.timestampMs < config.minShotDurationMs ||
      draft.timestampMs >= sourceDurationMs;

  for (final draft in sorted) {
    if (tooCloseToStart(draft) || tooCloseToEnd(draft)) {
      suppress(draft);
      continue;
    }
    if (accepted.isEmpty) {
      accepted.add(draft);
      continue;
    }
    final previous = accepted.last;
    if (draft.timestampMs - previous.timestampMs >= config.minShotDurationMs) {
      accepted.add(draft);
      continue;
    }
    // Competing candidates inside the minimum-shot window: keep the
    // higher score (tie: keep the earlier cut).
    if (draft.score > previous.score) {
      suppress(previous);
      accepted[accepted.length - 1] = draft;
    } else {
      suppress(draft);
    }
  }

  return accepted;
}

DetectedSceneCut _finalizeCut(
  _CutDraft draft, {
  required int cutIndex,
  required SceneCutConfig config,
}) {
  var timestampMs = draft.timestampMs;
  if (timestampMs != config.alignTimestampMs(timestampMs)) {
    timestampMs = config.alignTimestampMs(timestampMs);
  }
  return DetectedSceneCut(
    cutIndex: cutIndex,
    frameIndex: frameIndexAtMs(timestampMs, config.fps),
    timestampMs: timestampMs,
    rawTimestampMs: draft.rawTimestampMs,
    kind: draft.kind,
    score: draft.score,
    histogramDiff: draft.histogramDiff,
    confidence: draft.confidence,
    dissolveSpanMs: draft.dissolveSpanMs,
  );
}

List<DetectedShotSegment> _buildShots({
  required SceneCutConfig config,
  required int sourceDurationMs,
  required int frameCount,
  required List<DetectedSceneCut> cuts,
  required List<FrameChangeSample> samples,
}) {
  final boundaries = <int>[
    0,
    for (final cut in cuts) cut.timestampMs,
    sourceDurationMs,
  ];
  final frameBoundaries = <int>[
    0,
    for (final cut in cuts) cut.frameIndex,
    frameCount,
  ];
  final shots = <DetectedShotSegment>[];
  for (var i = 0; i < boundaries.length - 1; i++) {
    final startMs = boundaries[i];
    final endMs = boundaries[i + 1];
    final startFrame = frameBoundaries[i];
    final endFrame = frameBoundaries[i + 1];
    shots.add(
      DetectedShotSegment(
        shotIndex: i,
        shotId: shotIdForIndex(i),
        startFrame: startFrame,
        endFrame: endFrame,
        startMs: startMs,
        endMs: endMs,
        entryCutKind: i == 0 ? null : cuts[i - 1].kind,
        averageSceneScore: _averageScore(
          samples: samples,
          startMs: startMs,
          endMs: endMs,
        ),
      ),
    );
  }
  return shots;
}

double _averageScore({
  required List<FrameChangeSample> samples,
  required int startMs,
  required int endMs,
}) {
  var sum = 0.0;
  var count = 0;
  for (final sample in samples) {
    if (sample.timestampMs < startMs) continue;
    if (sample.timestampMs >= endMs) break;
    sum += sample.sceneScore;
    count += 1;
  }
  if (count <= 0) return 0;
  return canonicalDouble(sum / count, 'averageSceneScore');
}

List<NleClipSplitAction> _buildNleActions({
  required List<DetectedSceneCut> cuts,
  required List<DetectedShotSegment> shots,
}) {
  return [
    for (var i = 0; i < cuts.length; i++)
      NleClipSplitAction(
        cutTimestampMs: cuts[i].timestampMs,
        cutFrameIndex: cuts[i].frameIndex,
        leftClipRangeMs: ClipRangeMs(
          startMs: shots[i].startMs,
          endMs: shots[i].endMs,
        ),
        rightClipRangeMs: ClipRangeMs(
          startMs: shots[i + 1].startMs,
          endMs: shots[i + 1].endMs,
        ),
        splitOrder: i,
        cutKind: cuts[i].kind,
      ),
  ];
}

FfmpegShotSliceCommand _buildSliceCommand(DetectedShotSegment shot) {
  final startSec = formatTrimSeconds(shot.startMs);
  final durationSec = formatTrimSeconds(shot.durationMs);
  final endSec = formatTrimSeconds(shot.endMs);
  final outputFilename = '${shot.shotId}.mp4';
  return FfmpegShotSliceCommand(
    shotId: shot.shotId,
    shotIndex: shot.shotIndex,
    startSec: startSec,
    durationSec: durationSec,
    endSec: endSec,
    outputFilename: outputFilename,
    args: buildFfmpegSliceArgs(
      startSec: startSec,
      durationSec: durationSec,
      outputFilename: outputFilename,
    ),
  );
}

int _compareSuppressed(SuppressedCutCandidate a, SuppressedCutCandidate b) {
  final byTime = a.timestampMs.compareTo(b.timestampMs);
  if (byTime != 0) return byTime;
  final byFrame = a.frameIndex.compareTo(b.frameIndex);
  if (byFrame != 0) return byFrame;
  return a.reason.id.compareTo(b.reason.id);
}
