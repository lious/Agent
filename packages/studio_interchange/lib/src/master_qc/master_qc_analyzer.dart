/// Deterministic Master QC analyzer for black frames, freezes, A/V
/// sync, loudness / clipping, and subtitle geometry.
/// Web-safe: this library does not import the dart IO library.
library;

import 'master_qc_probe.dart';
import 'master_qc_profile.dart';
import 'master_qc_report.dart';
import 'master_qc_types.dart';

/// Runs the five Master QC detectors against a probe payload.
final class MasterQcAnalyzer {
  const MasterQcAnalyzer();

  /// Analyze [input] against [profile] and return a deterministic report.
  MasterQcReport analyze({
    required MasterQcProfile profile,
    required MasterQcProbeInput input,
  }) {
    final issues = <MasterQcIssue>[
      ..._detectBlackFrames(profile, input),
      ..._detectFreezeFrames(profile, input),
      ..._detectAvSync(profile, input),
      ..._detectAudio(profile, input),
      ..._detectSubtitles(profile, input),
    ];
    return MasterQcReport(
      masterId: input.masterId,
      title: input.title,
      durationMs: input.durationMs,
      fps: input.fps,
      width: input.width,
      height: input.height,
      profile: profile,
      issues: issues,
    );
  }

  List<MasterQcIssue> _detectBlackFrames(
    MasterQcProfile profile,
    MasterQcProbeInput input,
  ) {
    final segments = _mergeSegments([
      ...input.blackSegments,
      ..._segmentsFromSamples(
        input: input,
        isMatch: (sample) =>
            sample.isBlack ?? sample.luma <= profile.blackLumaThreshold,
      ),
    ], frameDurationMs: input.frameDurationMs);
    final issues = <MasterQcIssue>[];
    for (final segment in segments) {
      final duration = segment.durationMs;
      if (duration <= 0) {
        continue;
      }
      final atHead = segment.startMs <= 0;
      final atTail = segment.endMs >= input.durationMs;
      final isHeadTail = atHead || atTail;
      final MasterQcSeverity severity;
      final String code;
      if (duration > profile.maxBlackFrameDurationMs) {
        severity = MasterQcSeverity.blocker;
        code = MasterQcIssueCode.blackFrameDuration;
      } else if (duration > profile.warningBlackFrameDurationMs) {
        severity = MasterQcSeverity.warning;
        code = MasterQcIssueCode.blackFrameDuration;
      } else if (isHeadTail) {
        severity = MasterQcSeverity.info;
        code = MasterQcIssueCode.blackFrameHeadTail;
      } else {
        severity = MasterQcSeverity.info;
        code = MasterQcIssueCode.blackFrameDuration;
      }
      final threshold = severity == MasterQcSeverity.blocker
          ? profile.maxBlackFrameDurationMs
          : profile.warningBlackFrameDurationMs;
      final location = isHeadTail
          ? (atHead && atTail
                ? 'program-length'
                : atHead
                ? 'head'
                : 'tail')
          : 'mid-program';
      issues.add(
        _issue(
          code: code,
          category: MasterQcIssueCategory.blackFrame,
          severity: severity,
          startMs: segment.startMs,
          endMs: segment.endMs,
          fps: input.fps,
          measuredValue: duration.toDouble(),
          thresholdValue: threshold.toDouble(),
          unit: 'ms',
          message: severity == MasterQcSeverity.info
              ? 'Short $location black segment of $duration ms is within '
                    'the ${profile.warningBlackFrameDurationMs} ms warning '
                    'budget.'
              : 'Black segment of $duration ms at $location exceeds the '
                    '$threshold ms ${severity.name} threshold '
                    '(luma <= ${profile.blackLumaThreshold}).',
          remediation: severity == MasterQcSeverity.info
              ? 'No action required; confirm the fade or slug is intentional.'
              : 'Trim or lift the black segment so its continuous duration '
                    'stays within ${profile.maxBlackFrameDurationMs} ms, or '
                    'replace it with intended program pictures.',
        ),
      );
    }
    return issues;
  }

  List<MasterQcIssue> _detectFreezeFrames(
    MasterQcProfile profile,
    MasterQcProbeInput input,
  ) {
    final segments = _mergeSegments([
      ...input.freezeSegments,
      ..._segmentsFromSamples(
        input: input,
        isMatch: (sample) {
          if (sample.isFrozen != null) {
            return sample.isFrozen!;
          }
          final motion = sample.motion;
          if (motion == null) {
            return false;
          }
          return motion <= profile.freezeMotionThreshold;
        },
        requireConsecutive: true,
      ),
    ], frameDurationMs: input.frameDurationMs);
    final issues = <MasterQcIssue>[];
    for (final segment in segments) {
      final duration = segment.durationMs;
      if (duration <= 0) {
        continue;
      }
      final MasterQcSeverity severity;
      if (duration > profile.maxFreezeFrameDurationMs) {
        severity = MasterQcSeverity.blocker;
      } else if (duration > profile.warningFreezeFrameDurationMs) {
        severity = MasterQcSeverity.warning;
      } else {
        // Sub-warning freezes are ignored so locked-off held frames of
        // a single frame or two do not clutter the report.
        continue;
      }
      final threshold = severity == MasterQcSeverity.blocker
          ? profile.maxFreezeFrameDurationMs
          : profile.warningFreezeFrameDurationMs;
      issues.add(
        _issue(
          code: MasterQcIssueCode.freezeFrameDuration,
          category: MasterQcIssueCategory.freezeFrame,
          severity: severity,
          startMs: segment.startMs,
          endMs: segment.endMs,
          fps: input.fps,
          measuredValue: duration.toDouble(),
          thresholdValue: threshold.toDouble(),
          unit: 'ms',
          message:
              'Freeze-frame segment of $duration ms exceeds the '
              '$threshold ms ${severity.name} threshold '
              '(motion <= ${profile.freezeMotionThreshold}).',
          remediation:
              'Restore motion, cut away from the held frame, or '
              'shorten the freeze to at most '
              '${profile.maxFreezeFrameDurationMs} ms.',
        ),
      );
    }
    return issues;
  }

  List<MasterQcIssue> _detectAvSync(
    MasterQcProfile profile,
    MasterQcProbeInput input,
  ) {
    final issues = <MasterQcIssue>[];
    for (final sample in input.avSyncSamples) {
      final absOffset = sample.offsetMs.abs();
      final MasterQcSeverity severity;
      if (absOffset > profile.maxAvSyncDriftMs) {
        severity = MasterQcSeverity.blocker;
      } else if (absOffset > profile.warningAvSyncDriftMs) {
        severity = MasterQcSeverity.warning;
      } else {
        continue;
      }
      final threshold = severity == MasterQcSeverity.blocker
          ? profile.maxAvSyncDriftMs
          : profile.warningAvSyncDriftMs;
      final direction = sample.offsetMs > 0 ? 'leads' : 'lags';
      issues.add(
        _issue(
          code: MasterQcIssueCode.avSyncDrift,
          category: MasterQcIssueCategory.avSyncDrift,
          severity: severity,
          startMs: sample.timestampMs,
          endMs: sample.timestampMs,
          fps: input.fps,
          measuredValue: sample.offsetMs,
          thresholdValue: threshold,
          unit: 'ms',
          message:
              'A/V sync offset of ${sample.offsetMs} ms (audio $direction '
              'picture) exceeds the $threshold ms ${severity.name} budget.',
          remediation:
              'Slip the audio or video by '
              '${sample.offsetMs} ms so the absolute offset stays within '
              '${profile.maxAvSyncDriftMs} ms.',
        ),
      );
    }
    return issues;
  }

  List<MasterQcIssue> _detectAudio(
    MasterQcProfile profile,
    MasterQcProbeInput input,
  ) {
    final issues = <MasterQcIssue>[];
    final integrated = input.integratedLoudnessLufs;
    if (integrated != null) {
      final delta = (integrated - profile.targetLoudnessLufs).abs();
      final MasterQcSeverity? severity;
      if (delta > profile.loudnessToleranceLu) {
        severity = MasterQcSeverity.blocker;
      } else if (delta > profile.warningLoudnessToleranceLu) {
        severity = MasterQcSeverity.warning;
      } else {
        severity = null;
      }
      if (severity != null) {
        final threshold = severity == MasterQcSeverity.blocker
            ? profile.loudnessToleranceLu
            : profile.warningLoudnessToleranceLu;
        final direction = integrated > profile.targetLoudnessLufs
            ? 'above'
            : 'below';
        issues.add(
          _issue(
            code: MasterQcIssueCode.audioLoudnessIntegrated,
            category: MasterQcIssueCategory.audioClippingLoudness,
            severity: severity,
            startMs: 0,
            endMs: input.durationMs,
            fps: input.fps,
            measuredValue: integrated,
            thresholdValue: profile.targetLoudnessLufs,
            unit: 'LUFS',
            message:
                'Integrated loudness of $integrated LUFS is $direction '
                'the ${profile.targetLoudnessLufs} LUFS target by $delta LU '
                '(${severity.name} tolerance $threshold LU).',
            remediation:
                'Apply a program-level gain of '
                '${profile.targetLoudnessLufs - integrated} dB and '
                're-measure to land inside '
                '±${profile.loudnessToleranceLu} LU of '
                '${profile.targetLoudnessLufs} LUFS.',
          ),
        );
      }
    }

    for (final segment in input.audioSegments) {
      if (segment.clippedSampleCount > 0) {
        issues.add(
          _issue(
            code: MasterQcIssueCode.audioClipping,
            category: MasterQcIssueCategory.audioClippingLoudness,
            severity: MasterQcSeverity.blocker,
            startMs: segment.startMs,
            endMs: segment.endMs,
            fps: input.fps,
            measuredValue: segment.clippedSampleCount.toDouble(),
            thresholdValue: 0.0,
            unit: 'samples',
            relatedId: '${segment.startMs}-${segment.endMs}',
            message:
                'Audio segment contains ${segment.clippedSampleCount} '
                'clipped samples.',
            remediation:
                'Lower the level or add true-peak limiting so no '
                'sample hits 0 dBFS, then re-export the mix.',
          ),
        );
      }
      final peak = segment.truePeakDbtp;
      if (peak != null) {
        final MasterQcSeverity? severity;
        if (peak > profile.maxTruePeakDbtp) {
          severity = MasterQcSeverity.blocker;
        } else if (peak > profile.warningTruePeakDbtp) {
          severity = MasterQcSeverity.warning;
        } else {
          severity = null;
        }
        if (severity != null) {
          final threshold = severity == MasterQcSeverity.blocker
              ? profile.maxTruePeakDbtp
              : profile.warningTruePeakDbtp;
          issues.add(
            _issue(
              code: MasterQcIssueCode.audioTruePeak,
              category: MasterQcIssueCategory.audioClippingLoudness,
              severity: severity,
              startMs: segment.startMs,
              endMs: segment.endMs,
              fps: input.fps,
              measuredValue: peak,
              thresholdValue: threshold,
              unit: 'dBTP',
              relatedId: '${segment.startMs}-${segment.endMs}',
              message:
                  'True peak of $peak dBTP exceeds the $threshold dBTP '
                  '${severity.name} ceiling.',
              remediation:
                  'Apply true-peak limiting at or below '
                  '${profile.maxTruePeakDbtp} dBTP and re-export.',
            ),
          );
        }
      }
    }
    return issues;
  }

  List<MasterQcIssue> _detectSubtitles(
    MasterQcProfile profile,
    MasterQcProbeInput input,
  ) {
    final issues = <MasterQcIssue>[];
    final safe = profile.subtitleSafeArea;
    for (final cue in input.subtitleCues) {
      final outOfTime = cue.startMs < 0 || cue.endMs > input.durationMs;
      if (outOfTime) {
        final measured = cue.startMs < 0
            ? cue.startMs.toDouble()
            : cue.endMs.toDouble();
        final threshold = cue.startMs < 0 ? 0.0 : input.durationMs.toDouble();
        issues.add(
          _issue(
            code: MasterQcIssueCode.subtitleTimeRange,
            category: MasterQcIssueCategory.subtitleBounds,
            severity: MasterQcSeverity.blocker,
            startMs: cue.startMs,
            endMs: cue.endMs,
            fps: input.fps,
            measuredValue: measured,
            thresholdValue: threshold,
            unit: 'ms',
            relatedId: cue.cueId,
            message: cue.startMs < 0
                ? 'Subtitle cue "${cue.cueId}" starts at ${cue.startMs} ms, '
                      'before the master origin.'
                : 'Subtitle cue "${cue.cueId}" ends at ${cue.endMs} ms, '
                      'past the master duration of ${input.durationMs} ms.',
            remediation:
                'Trim or move the cue so it stays inside '
                '0..=${input.durationMs} ms.',
          ),
        );
      }

      final outLeft = cue.left < 0.0 ? -cue.left : 0.0;
      final outTop = cue.top < 0.0 ? -cue.top : 0.0;
      final outRight = cue.right > 1.0 ? cue.right - 1.0 : 0.0;
      final outBottom = cue.bottom > 1.0 ? cue.bottom - 1.0 : 0.0;
      final frameOverflow = [
        outLeft,
        outTop,
        outRight,
        outBottom,
      ].reduce((a, b) => a > b ? a : b);
      if (frameOverflow > 0.0) {
        issues.add(
          _issue(
            code: MasterQcIssueCode.subtitleOutOfFrame,
            category: MasterQcIssueCategory.subtitleBounds,
            severity: MasterQcSeverity.blocker,
            startMs: cue.startMs,
            endMs: cue.endMs,
            fps: input.fps,
            measuredValue: frameOverflow,
            thresholdValue: 0.0,
            unit: 'normalized',
            relatedId: cue.cueId,
            message:
                'Subtitle cue "${cue.cueId}" extends outside the frame '
                'by $frameOverflow (box ${cue.left}, ${cue.top}, '
                '${cue.right}, ${cue.bottom}).',
            remediation:
                'Reposition or scale the cue so every edge stays '
                'inside the unit square (0..=1).',
          ),
        );
        continue;
      }

      final invLeft = safe.left - cue.left;
      final invTop = safe.top - cue.top;
      final invRight = cue.right - (1.0 - safe.right);
      final invBottom = cue.bottom - (1.0 - safe.bottom);
      final invasion = [
        invLeft,
        invTop,
        invRight,
        invBottom,
      ].reduce((a, b) => a > b ? a : b);
      if (invasion > safe.overflowTolerance) {
        issues.add(
          _issue(
            code: MasterQcIssueCode.subtitleSafeArea,
            category: MasterQcIssueCategory.subtitleBounds,
            severity: MasterQcSeverity.warning,
            startMs: cue.startMs,
            endMs: cue.endMs,
            fps: input.fps,
            measuredValue: invasion,
            thresholdValue: safe.overflowTolerance,
            unit: 'normalized',
            relatedId: cue.cueId,
            message:
                'Subtitle cue "${cue.cueId}" invades the title-safe '
                'area by $invasion (safe insets L${safe.left} R${safe.right} '
                'T${safe.top} B${safe.bottom}, tolerance '
                '${safe.overflowTolerance}).',
            remediation:
                'Keep the cue inside the title-safe rectangle '
                '(${safe.left}, ${safe.top})–(${1.0 - safe.right}, '
                '${1.0 - safe.bottom}).',
          ),
        );
      }
    }
    return issues;
  }

  List<VideoSegmentProbe> _segmentsFromSamples({
    required MasterQcProbeInput input,
    required bool Function(VideoFrameLumaSample sample) isMatch,
    bool requireConsecutive = false,
  }) {
    if (input.lumaSamples.isEmpty) {
      return const [];
    }
    final samples = [...input.lumaSamples]
      ..sort((a, b) {
        final byTime = a.timestampMs.compareTo(b.timestampMs);
        if (byTime != 0) return byTime;
        final byLuma = a.luma.compareTo(b.luma);
        if (byLuma != 0) return byLuma;
        return (a.motion ?? 0.0).compareTo(b.motion ?? 0.0);
      });
    final frameMs = input.frameDurationMs;
    final gapMs = frameMs * 1.5;
    final segments = <VideoSegmentProbe>[];
    int? runStart;
    int? runEnd;
    var runCount = 0;
    void flush() {
      if (runStart == null || runEnd == null) {
        return;
      }
      if (requireConsecutive && runCount < 2) {
        runStart = null;
        runEnd = null;
        runCount = 0;
        return;
      }
      var end = (runEnd! + frameMs).round();
      if (end > input.durationMs) {
        end = input.durationMs;
      }
      if (end < runStart!) {
        end = runStart!;
      }
      segments.add(VideoSegmentProbe(startMs: runStart!, endMs: end));
      runStart = null;
      runEnd = null;
      runCount = 0;
    }

    int? lastTs;
    for (final sample in samples) {
      if (sample.timestampMs < 0 || sample.timestampMs > input.durationMs) {
        continue;
      }
      final match = isMatch(sample);
      if (!match) {
        flush();
        lastTs = sample.timestampMs;
        continue;
      }
      if (runStart == null) {
        runStart = sample.timestampMs;
        runEnd = sample.timestampMs;
        runCount = 1;
      } else if (lastTs != null && sample.timestampMs - lastTs > gapMs) {
        flush();
        runStart = sample.timestampMs;
        runEnd = sample.timestampMs;
        runCount = 1;
      } else {
        runEnd = sample.timestampMs;
        runCount += 1;
      }
      lastTs = sample.timestampMs;
    }
    flush();
    return segments;
  }

  List<VideoSegmentProbe> _mergeSegments(
    List<VideoSegmentProbe> segments, {
    required double frameDurationMs,
  }) {
    if (segments.isEmpty) {
      return const [];
    }
    final sorted = [...segments]
      ..sort((a, b) {
        final byStart = a.startMs.compareTo(b.startMs);
        if (byStart != 0) return byStart;
        return a.endMs.compareTo(b.endMs);
      });
    final slack = frameDurationMs.round();
    final merged = <VideoSegmentProbe>[];
    var currentStart = sorted.first.startMs;
    var currentEnd = sorted.first.endMs;
    for (var i = 1; i < sorted.length; i++) {
      final next = sorted[i];
      if (next.startMs <= currentEnd + slack) {
        if (next.endMs > currentEnd) {
          currentEnd = next.endMs;
        }
      } else {
        merged.add(VideoSegmentProbe(startMs: currentStart, endMs: currentEnd));
        currentStart = next.startMs;
        currentEnd = next.endMs;
      }
    }
    merged.add(VideoSegmentProbe(startMs: currentStart, endMs: currentEnd));
    return merged;
  }

  MasterQcIssue _issue({
    required String code,
    required MasterQcIssueCategory category,
    required MasterQcSeverity severity,
    required int startMs,
    required int endMs,
    required double fps,
    required double measuredValue,
    required double thresholdValue,
    required String unit,
    required String message,
    required String remediation,
    String? relatedId,
  }) {
    final issueId = relatedId == null
        ? '$code:$startMs-$endMs'
        : '$code:$relatedId:$startMs-$endMs';
    return MasterQcIssue(
      issueId: issueId,
      code: code,
      category: category,
      severity: severity,
      startMs: startMs,
      endMs: endMs,
      fps: fps,
      measuredValue: measuredValue,
      thresholdValue: thresholdValue,
      unit: unit,
      message: message,
      remediation: remediation,
    );
  }
}
