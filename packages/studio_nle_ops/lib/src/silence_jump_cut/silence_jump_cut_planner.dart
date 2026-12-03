/// Silence / filler jump-cut planner and FFmpeg 7.1.5 filter-graph
/// compiler. Web-safe: no dart:io.
library;

import 'jump_cut_json.dart';
import 'jump_cut_models.dart';
import 'silence_jump_cut_config.dart';
import 'silence_jump_cut_plan.dart';

/// Compiles a validated [SilenceJumpCutConfig] plus either a level
/// envelope or a pre-detected silence list into a deterministic
/// [SilenceJumpCutPlan]. The planner never mutates its inputs and
/// never imports dart:io.
final class SilenceJumpCutPlanner {
  const SilenceJumpCutPlanner();

  /// Detect continuous silence from an ordered RMS / peak envelope and
  /// plan the jump cut. A sample is silent when both [AudioLevelSample.rmsDb]
  /// and [AudioLevelSample.peakDb] are at or below
  /// [SilenceJumpCutConfig.silenceThresholdDb]. Each sample holds its
  /// level from its timestamp until the next sample (the last sample
  /// holds through [sourceDurationMs]; a leading gap before the first
  /// sample inherits that first sample's level).
  SilenceJumpCutPlan planFromLevelEnvelope({
    required double sourceDurationMs,
    required List<AudioLevelSample> samples,
    required SilenceJumpCutConfig config,
    List<FillerWordRegion> fillerRegions = const [],
  }) {
    final duration = _validateSourceDuration(sourceDurationMs);
    final silenceRanges = detectSilenceRanges(
      sourceDurationMs: duration,
      samples: samples,
      config: config,
    );
    return planFromSilenceRanges(
      sourceDurationMs: duration,
      silenceRanges: silenceRanges,
      config: config,
      fillerRegions: fillerRegions,
    );
  }

  /// Plan a jump cut from already-detected silence intervals and
  /// optional filler-word regions.
  SilenceJumpCutPlan planFromSilenceRanges({
    required double sourceDurationMs,
    required List<TimeRangeMs> silenceRanges,
    required SilenceJumpCutConfig config,
    List<FillerWordRegion> fillerRegions = const [],
  }) {
    final duration = _validateSourceDuration(sourceDurationMs);
    final silences = _clipAndMerge(duration, silenceRanges, 'silenceRanges');
    final fillers = _clipAndMerge(duration, [
      for (final filler in fillerRegions) filler.range,
    ], 'fillerRegions');

    final speech = _complement(duration, silences);
    final padded = _applyPads(duration, speech, config);
    final kept = _dropShort(
      _subtract(padded, fillers),
      config.minRetainedSegmentMs,
    );
    final retained = _buildRetained(kept, config);
    final removed = _classifyRemoved(duration, kept, fillers);
    final graphs = _compileFilterGraphs(retained);

    return SilenceJumpCutPlan(
      config: config,
      sourceDurationMs: duration,
      retainedSegments: retained,
      removedRanges: removed,
      filterGraph: graphs.av,
      audioFilterGraph: graphs.audio,
    );
  }

  /// Public helper used by tests and temporary E2E runners to turn an
  /// envelope into silence intervals without building a full plan.
  List<TimeRangeMs> detectSilenceRanges({
    required double sourceDurationMs,
    required List<AudioLevelSample> samples,
    required SilenceJumpCutConfig config,
  }) {
    final duration = _validateSourceDuration(sourceDurationMs);
    if (samples.isEmpty) {
      throw ArgumentError.value(samples, 'samples', 'must not be empty');
    }

    final ordered = List<AudioLevelSample>.from(samples)
      ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
    for (var i = 0; i < ordered.length; i++) {
      final sample = ordered[i];
      if (sample.timeMs > duration) {
        throw ArgumentError.value(
          sample.timeMs,
          'samples[$i].timeMs',
          'must be <= sourceDurationMs ($duration)',
        );
      }
      if (i > 0 && sample.timeMs <= ordered[i - 1].timeMs) {
        throw ArgumentError.value(
          sample.timeMs,
          'samples[$i].timeMs',
          'must be strictly increasing',
        );
      }
    }

    final threshold = config.silenceThresholdDb;
    final minDuration = config.minSilenceDurationMs;
    final ranges = <TimeRangeMs>[];
    double? silenceStart;

    void closeAt(double end) {
      if (silenceStart == null) return;
      final start = silenceStart!;
      if (end - start >= minDuration) {
        ranges.add(TimeRangeMs(startMs: start, endMs: end));
      }
      silenceStart = null;
    }

    bool isSilent(AudioLevelSample sample) =>
        sample.rmsDb <= threshold && sample.peakDb <= threshold;

    // Leading gap [0, first.timeMs) inherits the first sample's level.
    var cursor = 0.0;
    for (var i = 0; i < ordered.length; i++) {
      final sample = ordered[i];
      final windowEnd = i + 1 < ordered.length
          ? ordered[i + 1].timeMs
          : duration;
      final windowStart = i == 0 ? 0.0 : sample.timeMs;
      if (windowEnd <= windowStart && i != 0) continue;
      if (isSilent(sample)) {
        silenceStart ??= windowStart;
      } else {
        closeAt(windowStart);
      }
      cursor = windowEnd;
    }
    if (isSilent(ordered.last)) {
      closeAt(duration);
    } else {
      closeAt(cursor);
    }
    return ranges;
  }

  static double _validateSourceDuration(double sourceDurationMs) {
    requirePositive(sourceDurationMs, 'sourceDurationMs');
    return canonicalDouble(sourceDurationMs, 'sourceDurationMs');
  }

  static List<TimeRangeMs> _clipAndMerge(
    double duration,
    List<TimeRangeMs> ranges,
    String name,
  ) {
    final clipped = <TimeRangeMs>[];
    for (var i = 0; i < ranges.length; i++) {
      final range = ranges[i];
      if (range.startMs >= duration || range.endMs <= 0) {
        continue;
      }
      if (range.startMs < 0) {
        throw ArgumentError.value(
          range.startMs,
          '$name[$i].startMs',
          'must be >= 0',
        );
      }
      final start = range.startMs;
      final end = range.endMs > duration ? duration : range.endMs;
      if (end > start) {
        clipped.add(TimeRangeMs(startMs: start, endMs: end));
      }
    }
    return _merge(clipped);
  }

  static List<TimeRangeMs> _merge(List<TimeRangeMs> ranges) {
    if (ranges.isEmpty) return const [];
    final ordered = List<TimeRangeMs>.from(ranges)
      ..sort((a, b) {
        final start = a.startMs.compareTo(b.startMs);
        return start != 0 ? start : a.endMs.compareTo(b.endMs);
      });
    final merged = <TimeRangeMs>[];
    var start = ordered.first.startMs;
    var end = ordered.first.endMs;
    for (var i = 1; i < ordered.length; i++) {
      final range = ordered[i];
      if (range.startMs <= end) {
        if (range.endMs > end) end = range.endMs;
      } else {
        merged.add(TimeRangeMs(startMs: start, endMs: end));
        start = range.startMs;
        end = range.endMs;
      }
    }
    merged.add(TimeRangeMs(startMs: start, endMs: end));
    return merged;
  }

  static List<TimeRangeMs> _complement(
    double duration,
    List<TimeRangeMs> cuts,
  ) {
    final merged = _merge(cuts);
    final keep = <TimeRangeMs>[];
    var cursor = 0.0;
    for (final cut in merged) {
      if (cut.startMs > cursor) {
        keep.add(TimeRangeMs(startMs: cursor, endMs: cut.startMs));
      }
      if (cut.endMs > cursor) cursor = cut.endMs;
    }
    if (cursor < duration) {
      keep.add(TimeRangeMs(startMs: cursor, endMs: duration));
    }
    return keep;
  }

  static List<TimeRangeMs> _applyPads(
    double duration,
    List<TimeRangeMs> speech,
    SilenceJumpCutConfig config,
  ) {
    if (speech.isEmpty) return const [];
    final expanded = <TimeRangeMs>[];
    for (final range in speech) {
      var start = range.startMs - config.prePadMs;
      var end = range.endMs + config.postPadMs;
      if (start < 0) start = 0;
      if (end > duration) end = duration;
      if (end > start) {
        expanded.add(TimeRangeMs(startMs: start, endMs: end));
      }
    }
    return _merge(expanded);
  }

  static List<TimeRangeMs> _subtract(
    List<TimeRangeMs> keep,
    List<TimeRangeMs> cuts,
  ) {
    if (keep.isEmpty) return const [];
    if (cuts.isEmpty) return keep;
    final mergedCuts = _merge(cuts);
    final result = <TimeRangeMs>[];
    for (final range in keep) {
      var cursor = range.startMs;
      for (final cut in mergedCuts) {
        if (cut.endMs <= cursor) continue;
        if (cut.startMs >= range.endMs) break;
        final cutStart = cut.startMs > cursor ? cut.startMs : cursor;
        final cutEnd = cut.endMs < range.endMs ? cut.endMs : range.endMs;
        if (cutStart > cursor) {
          result.add(TimeRangeMs(startMs: cursor, endMs: cutStart));
        }
        cursor = cutEnd;
      }
      if (cursor < range.endMs) {
        result.add(TimeRangeMs(startMs: cursor, endMs: range.endMs));
      }
    }
    return result;
  }

  static List<TimeRangeMs> _dropShort(
    List<TimeRangeMs> ranges,
    double minDurationMs,
  ) {
    return [
      for (final range in ranges)
        if (range.durationMs >= minDurationMs) range,
    ];
  }

  static List<RetainedClipSegment> _buildRetained(
    List<TimeRangeMs> kept,
    SilenceJumpCutConfig config,
  ) {
    final segments = <RetainedClipSegment>[];
    var outputCursor = 0.0;
    for (var i = 0; i < kept.length; i++) {
      final range = kept[i];
      final duration = range.durationMs;
      final half = duration / 2.0;
      var fadeIn = config.audioFadeMs;
      var fadeOut = config.audioFadeMs;
      if (fadeIn > half) fadeIn = half;
      if (fadeOut > half) fadeOut = half;
      fadeIn = canonicalDouble(fadeIn, 'fadeInMs');
      fadeOut = canonicalDouble(fadeOut, 'fadeOutMs');
      final outputEnd = canonicalDouble(outputCursor + duration, 'outputEndMs');
      segments.add(
        RetainedClipSegment(
          index: i,
          sourceStartMs: range.startMs,
          sourceEndMs: range.endMs,
          outputStartMs: outputCursor,
          outputEndMs: outputEnd,
          fadeInMs: fadeIn,
          fadeOutMs: fadeOut,
        ),
      );
      outputCursor = outputEnd;
    }
    return segments;
  }

  static List<RemovedRange> _classifyRemoved(
    double duration,
    List<TimeRangeMs> kept,
    List<TimeRangeMs> fillers,
  ) {
    final holes = _complement(duration, kept);
    final mergedFillers = _merge(fillers);
    final removed = <RemovedRange>[];
    for (final hole in holes) {
      var cursor = hole.startMs;
      for (final filler in mergedFillers) {
        if (filler.endMs <= cursor) continue;
        if (filler.startMs >= hole.endMs) break;
        final start = filler.startMs > cursor ? filler.startMs : cursor;
        final end = filler.endMs < hole.endMs ? filler.endMs : hole.endMs;
        if (start > cursor) {
          removed.add(
            RemovedRange(
              startMs: cursor,
              endMs: start,
              reason: RemovalReason.silence,
            ),
          );
        }
        if (end > start) {
          removed.add(
            RemovedRange(
              startMs: start,
              endMs: end,
              reason: RemovalReason.filler,
            ),
          );
        }
        cursor = end;
      }
      if (cursor < hole.endMs) {
        removed.add(
          RemovedRange(
            startMs: cursor,
            endMs: hole.endMs,
            reason: RemovalReason.silence,
          ),
        );
      }
    }
    return removed;
  }

  static ({String av, String audio}) _compileFilterGraphs(
    List<RetainedClipSegment> segments,
  ) {
    if (segments.isEmpty) {
      return (av: '', audio: '');
    }

    final avParts = <String>[];
    final audioParts = <String>[];
    final avConcatInputs = StringBuffer();
    final audioConcatInputs = StringBuffer();

    for (final segment in segments) {
      final start = formatFilterNumber(msToSec(segment.sourceStartMs));
      final end = formatFilterNumber(msToSec(segment.sourceEndMs));
      final audioChain = _audioTrimChain(segment, start, end);
      avParts.add(
        '[0:v]trim=start=$start:end=$end,setpts=PTS-STARTPTS[v${segment.index}]',
      );
      avParts.add('[0:a]$audioChain[a${segment.index}]');
      audioParts.add('[0:a]$audioChain[a${segment.index}]');
      avConcatInputs.write('[v${segment.index}][a${segment.index}]');
      audioConcatInputs.write('[a${segment.index}]');
    }

    final count = segments.length;
    avParts.add('${avConcatInputs}concat=n=$count:v=1:a=1[vout][aout]');
    audioParts.add('${audioConcatInputs}concat=n=$count:v=0:a=1[aout]');
    return (av: avParts.join(';'), audio: audioParts.join(';'));
  }

  static String _audioTrimChain(
    RetainedClipSegment segment,
    String start,
    String end,
  ) {
    final buffer = StringBuffer(
      'atrim=start=$start:end=$end,asetpts=PTS-STARTPTS',
    );
    if (segment.fadeInMs > 0) {
      final fade = formatFilterNumber(msToSec(segment.fadeInMs));
      buffer.write(',afade=t=in:st=0:d=$fade');
    }
    if (segment.fadeOutMs > 0) {
      final fade = formatFilterNumber(msToSec(segment.fadeOutMs));
      final fadeStart = formatFilterNumber(
        msToSec(segment.durationMs - segment.fadeOutMs),
      );
      buffer.write(',afade=t=out:st=$fadeStart:d=$fade');
    }
    return buffer.toString();
  }
}
