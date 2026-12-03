/// Immutable probe / sample inputs consumed by [MasterQcAnalyzer].
/// Web-safe: this library does not import the dart IO library.
library;

import 'master_qc_validate.dart';

/// One timestamped video-frame luma / motion sample.
final class VideoFrameLumaSample {
  factory VideoFrameLumaSample({
    required int timestampMs,
    required double luma,
    double? motion,
    bool? isBlack,
    bool? isFrozen,
  }) {
    return VideoFrameLumaSample._(
      timestampMs: timestampMs,
      luma: canonicalizeFinite(luma, 'luma'),
      motion: motion == null ? null : canonicalizeFinite(motion, 'motion'),
      isBlack: isBlack,
      isFrozen: isFrozen,
    );
  }

  const VideoFrameLumaSample._({
    required this.timestampMs,
    required this.luma,
    required this.motion,
    required this.isBlack,
    required this.isFrozen,
  });

  final int timestampMs;

  /// Mean frame luma, typically in `0..=1`.
  final double luma;

  /// Mean absolute frame-to-frame difference, typically in `0..=1`.
  final double? motion;

  /// Optional explicit black-frame flag that overrides the luma test.
  final bool? isBlack;

  /// Optional explicit freeze-frame flag that overrides the motion test.
  final bool? isFrozen;

  @override
  bool operator ==(Object other) =>
      other is VideoFrameLumaSample &&
      other.timestampMs == timestampMs &&
      other.luma == luma &&
      other.motion == motion &&
      other.isBlack == isBlack &&
      other.isFrozen == isFrozen;

  @override
  int get hashCode => Object.hash(timestampMs, luma, motion, isBlack, isFrozen);
}

/// A pre-merged continuous black or freeze interval.
final class VideoSegmentProbe {
  factory VideoSegmentProbe({
    required int startMs,
    required int endMs,
    double? measuredValue,
  }) {
    requireTimeRange(startMs, endMs, 'endMs');
    return VideoSegmentProbe._(
      startMs: startMs,
      endMs: endMs,
      measuredValue: measuredValue == null
          ? null
          : canonicalizeFinite(measuredValue, 'measuredValue'),
    );
  }

  const VideoSegmentProbe._({
    required this.startMs,
    required this.endMs,
    required this.measuredValue,
  });

  final int startMs;
  final int endMs;
  final double? measuredValue;

  int get durationMs => endMs - startMs;

  @override
  bool operator ==(Object other) =>
      other is VideoSegmentProbe &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.measuredValue == measuredValue;

  @override
  int get hashCode => Object.hash(startMs, endMs, measuredValue);
}

/// One signed A/V sync offset sample. Positive [offsetMs] means audio
/// leads the picture; negative means audio lags.
final class AvSyncDriftSample {
  factory AvSyncDriftSample({
    required int timestampMs,
    required double offsetMs,
  }) {
    return AvSyncDriftSample._(
      timestampMs: timestampMs,
      offsetMs: canonicalizeFinite(offsetMs, 'offsetMs'),
    );
  }

  const AvSyncDriftSample._({
    required this.timestampMs,
    required this.offsetMs,
  });

  final int timestampMs;
  final double offsetMs;

  @override
  bool operator ==(Object other) =>
      other is AvSyncDriftSample &&
      other.timestampMs == timestampMs &&
      other.offsetMs == offsetMs;

  @override
  int get hashCode => Object.hash(timestampMs, offsetMs);
}

/// A true-peak / short-term / momentary loudness observation over a
/// time range, plus an optional clipped-sample count.
final class AudioLoudnessSegment {
  factory AudioLoudnessSegment({
    required int startMs,
    required int endMs,
    double? truePeakDbtp,
    double? momentaryLufs,
    double? shortTermLufs,
    int clippedSampleCount = 0,
  }) {
    requireTimeRange(startMs, endMs, 'endMs');
    return AudioLoudnessSegment._(
      startMs: startMs,
      endMs: endMs,
      truePeakDbtp: truePeakDbtp == null
          ? null
          : canonicalizeFinite(truePeakDbtp, 'truePeakDbtp'),
      momentaryLufs: momentaryLufs == null
          ? null
          : canonicalizeFinite(momentaryLufs, 'momentaryLufs'),
      shortTermLufs: shortTermLufs == null
          ? null
          : canonicalizeFinite(shortTermLufs, 'shortTermLufs'),
      clippedSampleCount: requireIntArg(
        clippedSampleCount,
        'clippedSampleCount',
      ),
    );
  }

  const AudioLoudnessSegment._({
    required this.startMs,
    required this.endMs,
    required this.truePeakDbtp,
    required this.momentaryLufs,
    required this.shortTermLufs,
    required this.clippedSampleCount,
  });

  final int startMs;
  final int endMs;
  final double? truePeakDbtp;
  final double? momentaryLufs;
  final double? shortTermLufs;
  final int clippedSampleCount;

  @override
  bool operator ==(Object other) =>
      other is AudioLoudnessSegment &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.truePeakDbtp == truePeakDbtp &&
      other.momentaryLufs == momentaryLufs &&
      other.shortTermLufs == shortTermLufs &&
      other.clippedSampleCount == clippedSampleCount;

  @override
  int get hashCode => Object.hash(
    startMs,
    endMs,
    truePeakDbtp,
    momentaryLufs,
    shortTermLufs,
    clippedSampleCount,
  );
}

/// Normalized bounding box and timing for one subtitle / caption cue.
final class SubtitleCueBounds {
  factory SubtitleCueBounds({
    required String cueId,
    required int startMs,
    required int endMs,
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    final id = requireNonEmptyString(cueId, 'cueId');
    requireTimeRange(startMs, endMs, 'endMs');
    final l = canonicalizeFinite(left, 'left');
    final t = canonicalizeFinite(top, 'top');
    final r = canonicalizeFinite(right, 'right');
    final b = canonicalizeFinite(bottom, 'bottom');
    if (r <= l) {
      throw ArgumentError.value(right, 'right', 'must be > left ($left)');
    }
    if (b <= t) {
      throw ArgumentError.value(bottom, 'bottom', 'must be > top ($top)');
    }
    return SubtitleCueBounds._(
      cueId: id,
      startMs: startMs,
      endMs: endMs,
      left: l,
      top: t,
      right: r,
      bottom: b,
    );
  }

  const SubtitleCueBounds._({
    required this.cueId,
    required this.startMs,
    required this.endMs,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String cueId;
  final int startMs;
  final int endMs;

  /// Normalized box edges in frame space (typically `0..=1`, but values
  /// outside the unit square are allowed so out-of-frame cues can be
  /// diagnosed rather than rejected at construction time).
  final double left;
  final double top;
  final double right;
  final double bottom;

  @override
  bool operator ==(Object other) =>
      other is SubtitleCueBounds &&
      other.cueId == cueId &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode =>
      Object.hash(cueId, startMs, endMs, left, top, right, bottom);
}

/// Complete, immutable probe payload for one finished master.
final class MasterQcProbeInput {
  factory MasterQcProbeInput({
    required String masterId,
    required String title,
    required int durationMs,
    required double fps,
    required int width,
    required int height,
    List<VideoFrameLumaSample> lumaSamples = const [],
    List<VideoSegmentProbe> blackSegments = const [],
    List<VideoSegmentProbe> freezeSegments = const [],
    List<AvSyncDriftSample> avSyncSamples = const [],
    double? integratedLoudnessLufs,
    List<AudioLoudnessSegment> audioSegments = const [],
    List<SubtitleCueBounds> subtitleCues = const [],
  }) {
    return MasterQcProbeInput._(
      masterId: requireNonEmptyString(masterId, 'masterId'),
      title: requireNonEmptyString(title, 'title'),
      durationMs: requireIntArg(durationMs, 'durationMs'),
      fps: requirePositiveFinite(fps, 'fps'),
      width: requireIntArg(width, 'width', min: 1),
      height: requireIntArg(height, 'height', min: 1),
      lumaSamples: List<VideoFrameLumaSample>.unmodifiable(lumaSamples),
      blackSegments: List<VideoSegmentProbe>.unmodifiable(blackSegments),
      freezeSegments: List<VideoSegmentProbe>.unmodifiable(freezeSegments),
      avSyncSamples: List<AvSyncDriftSample>.unmodifiable(avSyncSamples),
      integratedLoudnessLufs: integratedLoudnessLufs == null
          ? null
          : canonicalizeFinite(
              integratedLoudnessLufs,
              'integratedLoudnessLufs',
            ),
      audioSegments: List<AudioLoudnessSegment>.unmodifiable(audioSegments),
      subtitleCues: List<SubtitleCueBounds>.unmodifiable(subtitleCues),
    );
  }

  const MasterQcProbeInput._({
    required this.masterId,
    required this.title,
    required this.durationMs,
    required this.fps,
    required this.width,
    required this.height,
    required this.lumaSamples,
    required this.blackSegments,
    required this.freezeSegments,
    required this.avSyncSamples,
    required this.integratedLoudnessLufs,
    required this.audioSegments,
    required this.subtitleCues,
  });

  final String masterId;
  final String title;
  final int durationMs;
  final double fps;
  final int width;
  final int height;
  final List<VideoFrameLumaSample> lumaSamples;
  final List<VideoSegmentProbe> blackSegments;
  final List<VideoSegmentProbe> freezeSegments;
  final List<AvSyncDriftSample> avSyncSamples;
  final double? integratedLoudnessLufs;
  final List<AudioLoudnessSegment> audioSegments;
  final List<SubtitleCueBounds> subtitleCues;

  /// Duration of one display frame, in milliseconds.
  double get frameDurationMs => 1000.0 / fps;
}
