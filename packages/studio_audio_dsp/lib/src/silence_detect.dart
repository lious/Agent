/// Phase 6.01 energy-based silence / breath cut-candidate detector
/// and reversible ripple-delete planner.
///
/// Detection is RMS / dBFS only. It is not automatic speech
/// recognition, does not invent word timestamps, and does not claim
/// speaker separation. Web-safe: this library does not import dart:io.
library;

import 'dart:math' as math;

import 'buffer.dart';
import 'dsp_math.dart';

/// How detected net-crop intervals are applied as ripple deletes.
enum RippleApplyOrder {
  /// Delete later intervals first so earlier sample indexes stay valid.
  reverseChronological,

  /// Delete earlier intervals first; later operations use shifted indexes.
  chronological,
}

/// Tunables for energy-based silence / breath detection.
final class SilenceDetectionConfig {
  const SilenceDetectionConfig({
    this.thresholdDbFs = -40.0,
    this.minDurationSeconds = 0.15,
    this.prePaddingSeconds = 0.08,
    this.postPaddingSeconds = 0.08,
    this.windowSeconds = 0.02,
    this.hopSeconds = 0.01,
    this.breathMaxDurationSeconds = 0.40,
  });

  /// A hop is quiet when its RMS energy is at or below this dBFS.
  final double thresholdDbFs;

  /// Raw quiet regions shorter than this are ignored.
  final double minDurationSeconds;

  /// Seconds of quiet kept before the net cut (shrinks the start).
  final double prePaddingSeconds;

  /// Seconds of quiet kept after the net cut (shrinks the end).
  final double postPaddingSeconds;

  final double windowSeconds;
  final double hopSeconds;

  /// Raw quiet regions shorter than this (but at least [minDurationSeconds])
  /// are labelled `breath`; longer ones are labelled `silence`.
  final double breathMaxDurationSeconds;

  static const analysisMethod = 'energy-rms-dbfs';
  static const usesAutomaticSpeechRecognition = false;
  static const claimsSpeakerSeparation = false;

  Map<String, Object?> toJson() => {
    'thresholdDbFs': thresholdDbFs,
    'minDurationSeconds': minDurationSeconds,
    'prePaddingSeconds': prePaddingSeconds,
    'postPaddingSeconds': postPaddingSeconds,
    'windowSeconds': windowSeconds,
    'hopSeconds': hopSeconds,
    'breathMaxDurationSeconds': breathMaxDurationSeconds,
    'analysisMethod': analysisMethod,
    'usesAutomaticSpeechRecognition': usesAutomaticSpeechRecognition,
    'claimsSpeakerSeparation': claimsSpeakerSeparation,
  };
}

/// One energy-detected quiet region, with the net crop after padding.
final class SilenceCandidate {
  const SilenceCandidate({
    required this.startSample,
    required this.endSample,
    required this.cropStartSample,
    required this.cropEndSample,
    required this.sampleRate,
    required this.averageDbFs,
    required this.peakDbFs,
    required this.category,
    required this.netCropEmpty,
  });

  final int startSample;
  final int endSample;
  final int cropStartSample;
  final int cropEndSample;
  final int sampleRate;
  final double averageDbFs;
  final double peakDbFs;

  /// `silence` or `breath`. Energy heuristic only, not ASR.
  final String category;
  final bool netCropEmpty;

  double get startSeconds => startSample / sampleRate;
  double get endSeconds => endSample / sampleRate;
  double get cropStartSeconds => cropStartSample / sampleRate;
  double get cropEndSeconds => cropEndSample / sampleRate;
  int get rawDurationSamples => endSample - startSample;
  int get cropDurationSamples =>
      netCropEmpty ? 0 : cropEndSample - cropStartSample;
  double get rawDurationSeconds => rawDurationSamples / sampleRate;
  double get cropDurationSeconds => cropDurationSamples / sampleRate;

  static const analysisMethod = SilenceDetectionConfig.analysisMethod;
  static const usesAutomaticSpeechRecognition = false;

  String get method => analysisMethod;
  bool get isAutomaticSpeechRecognition => usesAutomaticSpeechRecognition;

  Map<String, Object?> toJson() => {
    'startSample': startSample,
    'endSample': endSample,
    'startSeconds': startSeconds,
    'endSeconds': endSeconds,
    'cropStartSample': cropStartSample,
    'cropEndSample': cropEndSample,
    'cropStartSeconds': cropStartSeconds,
    'cropEndSeconds': cropEndSeconds,
    'sampleRate': sampleRate,
    'averageDbFs': averageDbFs,
    'peakDbFs': peakDbFs,
    'category': category,
    'netCropEmpty': netCropEmpty,
    'analysisMethod': analysisMethod,
    'usesAutomaticSpeechRecognition': usesAutomaticSpeechRecognition,
  };
}

/// A kept span in both original and packed (post-ripple) sample indexes.
final class KeptSegment {
  const KeptSegment({
    required this.originalStartSample,
    required this.originalEndSample,
    required this.packedStartSample,
    required this.packedEndSample,
  });

  final int originalStartSample;
  final int originalEndSample;
  final int packedStartSample;
  final int packedEndSample;

  int get originalDurationSamples => originalEndSample - originalStartSample;
  int get packedDurationSamples => packedEndSample - packedStartSample;

  Map<String, Object?> toJson() => {
    'originalStartSample': originalStartSample,
    'originalEndSample': originalEndSample,
    'packedStartSample': packedStartSample,
    'packedEndSample': packedEndSample,
  };
}

/// One ripple delete (or its inverse insert) with explicit indexes.
final class RippleOperation {
  const RippleOperation({
    required this.startSample,
    required this.endSample,
    required this.shiftSamples,
    required this.originalStartSample,
    required this.originalEndSample,
    required this.category,
  });

  /// Sample index in the timeline as it exists when this op is applied.
  final int startSample;
  final int endSample;

  /// Negative for a delete, positive for an inverse insert.
  final int shiftSamples;
  final int originalStartSample;
  final int originalEndSample;
  final String category;

  int get durationSamples => endSample - startSample;

  Map<String, Object?> toJson() => {
    'startSample': startSample,
    'endSample': endSample,
    'shiftSamples': shiftSamples,
    'originalStartSample': originalStartSample,
    'originalEndSample': originalEndSample,
    'category': category,
    'durationSamples': durationSamples,
  };
}

/// Snapshot used to restore deleted quiet ranges structurally.
///
/// `restoreMode` is `silence-fill` when the removed energy sits at the
/// digital floor (zeros may be re-inserted); otherwise `range-only`
/// (the NLE should restore media from the original source span).
final class RippleIntervalSnapshot {
  const RippleIntervalSnapshot({
    required this.originalStartSample,
    required this.originalEndSample,
    required this.restoreInsertSample,
    required this.category,
    required this.restoreMode,
    required this.averageDbFs,
  });

  final int originalStartSample;
  final int originalEndSample;
  final int restoreInsertSample;
  final String category;
  final String restoreMode;
  final double averageDbFs;

  int get durationSamples => originalEndSample - originalStartSample;

  Map<String, Object?> toJson() => {
    'originalStartSample': originalStartSample,
    'originalEndSample': originalEndSample,
    'restoreInsertSample': restoreInsertSample,
    'category': category,
    'restoreMode': restoreMode,
    'averageDbFs': averageDbFs,
    'durationSamples': durationSamples,
  };
}

/// Deterministic, reversible ripple-delete plan for an NLE.
final class RippleDeletePlan {
  const RippleDeletePlan({
    required this.applyOrder,
    required this.operations,
    required this.inverseOperations,
    required this.keptSegments,
    required this.snapshots,
    required this.originalFrames,
    required this.resultFrames,
    required this.sampleRate,
  });

  final RippleApplyOrder applyOrder;
  final List<RippleOperation> operations;
  final List<RippleOperation> inverseOperations;
  final List<KeptSegment> keptSegments;
  final List<RippleIntervalSnapshot> snapshots;
  final int originalFrames;
  final int resultFrames;
  final int sampleRate;

  bool get isIdentity => operations.isEmpty;

  /// Packed timeline after applying [operations] to `[0, originalFrames)`.
  List<(int start, int end)> get packedRanges => [
    for (final kept in keptSegments)
      (kept.packedStartSample, kept.packedEndSample),
  ];

  /// Original ranges that remain after the cuts.
  List<(int start, int end)> get originalKeptRanges => [
    for (final kept in keptSegments)
      (kept.originalStartSample, kept.originalEndSample),
  ];

  /// Rebuild the original `[0, originalFrames)` span list from the
  /// packed result plus snapshots (structural inverse).
  List<(int start, int end)> restoreOriginalRanges() {
    final restored = <(int, int)>[
      for (final kept in keptSegments)
        (kept.originalStartSample, kept.originalEndSample),
    ];
    for (final snap in snapshots) {
      restored.add((snap.originalStartSample, snap.originalEndSample));
    }
    restored.sort((a, b) => a.$1.compareTo(b.$1));
    return restored;
  }

  Map<String, Object?> toJson() => {
    'applyOrder': applyOrder.name,
    'operations': [for (final op in operations) op.toJson()],
    'inverseOperations': [for (final op in inverseOperations) op.toJson()],
    'keptSegments': [for (final kept in keptSegments) kept.toJson()],
    'snapshots': [for (final snap in snapshots) snap.toJson()],
    'originalFrames': originalFrames,
    'resultFrames': resultFrames,
    'sampleRate': sampleRate,
    'isIdentity': isIdentity,
  };
}

final class SilenceDetectionResult {
  const SilenceDetectionResult({
    required this.config,
    required this.candidates,
    required this.plan,
    required this.sampleRate,
    required this.frames,
  });

  final SilenceDetectionConfig config;
  final List<SilenceCandidate> candidates;
  final RippleDeletePlan plan;
  final int sampleRate;
  final int frames;

  static const analysisMethod = SilenceDetectionConfig.analysisMethod;
  static const usesAutomaticSpeechRecognition = false;
  static const claimsSpeakerSeparation = false;

  String get method => analysisMethod;
  bool get isAutomaticSpeechRecognition => usesAutomaticSpeechRecognition;
  bool get claimsSeparatedSpeakers => claimsSpeakerSeparation;

  List<SilenceCandidate> get cropCandidates => [
    for (final candidate in candidates)
      if (!candidate.netCropEmpty) candidate,
  ];

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'candidates': [for (final c in candidates) c.toJson()],
    'plan': plan.toJson(),
    'sampleRate': sampleRate,
    'frames': frames,
    'analysisMethod': analysisMethod,
    'usesAutomaticSpeechRecognition': usesAutomaticSpeechRecognition,
    'claimsSpeakerSeparation': claimsSpeakerSeparation,
  };
}

/// Detects quiet regions from RMS energy and builds a ripple-delete plan.
final class SilenceCandidateDetector {
  const SilenceCandidateDetector();

  SilenceDetectionResult detect(
    AudioBuffer buffer, {
    SilenceDetectionConfig config = const SilenceDetectionConfig(),
    RippleApplyOrder applyOrder = RippleApplyOrder.reverseChronological,
  }) {
    _validate(config);
    final raw = _rawRegions(buffer, config);
    final candidates = <SilenceCandidate>[
      for (final region in raw) _toCandidate(buffer, config, region),
    ];
    final plan = _buildPlan(
      frames: buffer.frames,
      sampleRate: buffer.sampleRate,
      candidates: candidates,
      applyOrder: applyOrder,
    );
    return SilenceDetectionResult(
      config: config,
      candidates: List.unmodifiable(candidates),
      plan: plan,
      sampleRate: buffer.sampleRate,
      frames: buffer.frames,
    );
  }

  static void _validate(SilenceDetectionConfig config) {
    if (!config.thresholdDbFs.isFinite ||
        !config.minDurationSeconds.isFinite ||
        !config.prePaddingSeconds.isFinite ||
        !config.postPaddingSeconds.isFinite ||
        !config.windowSeconds.isFinite ||
        !config.hopSeconds.isFinite ||
        !config.breathMaxDurationSeconds.isFinite ||
        config.minDurationSeconds < 0 ||
        config.prePaddingSeconds < 0 ||
        config.postPaddingSeconds < 0 ||
        config.windowSeconds <= 0 ||
        config.hopSeconds <= 0 ||
        config.breathMaxDurationSeconds < 0) {
      throw ArgumentError('invalid silence detection config');
    }
  }

  static List<_RawRegion> _rawRegions(
    AudioBuffer buffer,
    SilenceDetectionConfig config,
  ) {
    if (buffer.frames == 0) return const [];
    final hop = math.max(1, (config.hopSeconds * buffer.sampleRate).round());
    final window = math.max(
      hop,
      (config.windowSeconds * buffer.sampleRate).round(),
    );
    final minSamples = math.max(
      1,
      (config.minDurationSeconds * buffer.sampleRate).round(),
    );

    final quiet = <bool>[];
    final starts = <int>[];
    for (var start = 0; start < buffer.frames; start += hop) {
      final length = math.min(window, buffer.frames - start);
      if (length <= 0) break;
      final energy = _windowEnergy(buffer, start, length);
      quiet.add(energy.rmsDbFs <= config.thresholdDbFs);
      starts.add(start);
    }
    if (quiet.isEmpty) return const [];

    final merged = <_RawRegion>[];
    var index = 0;
    while (index < quiet.length) {
      if (!quiet[index]) {
        index += 1;
        continue;
      }
      final runStart = index;
      while (index < quiet.length && quiet[index]) {
        index += 1;
      }
      final startSample = starts[runStart];
      final lastStart = starts[index - 1];
      final endSample = math.min(buffer.frames, lastStart + hop);
      if (endSample - startSample < minSamples) continue;
      final energy = _windowEnergy(
        buffer,
        startSample,
        endSample - startSample,
      );
      merged.add(
        _RawRegion(
          startSample: startSample,
          endSample: endSample,
          averageDbFs: energy.averageDbFs,
          peakDbFs: energy.peakDbFs,
        ),
      );
    }
    return merged;
  }

  static SilenceCandidate _toCandidate(
    AudioBuffer buffer,
    SilenceDetectionConfig config,
    _RawRegion region,
  ) {
    final pre = (config.prePaddingSeconds * buffer.sampleRate).round();
    final post = (config.postPaddingSeconds * buffer.sampleRate).round();
    var cropStart = region.startSample + pre;
    var cropEnd = region.endSample - post;
    final empty = cropEnd <= cropStart;
    if (empty) {
      cropStart = region.startSample;
      cropEnd = region.startSample;
    }
    final rawSeconds =
        (region.endSample - region.startSample) / buffer.sampleRate;
    final category = rawSeconds < config.breathMaxDurationSeconds
        ? 'breath'
        : 'silence';
    return SilenceCandidate(
      startSample: region.startSample,
      endSample: region.endSample,
      cropStartSample: cropStart,
      cropEndSample: cropEnd,
      sampleRate: buffer.sampleRate,
      averageDbFs: region.averageDbFs,
      peakDbFs: region.peakDbFs,
      category: category,
      netCropEmpty: empty,
    );
  }

  static RippleDeletePlan _buildPlan({
    required int frames,
    required int sampleRate,
    required List<SilenceCandidate> candidates,
    required RippleApplyOrder applyOrder,
  }) {
    final cuts = [
      for (final candidate in candidates)
        if (!candidate.netCropEmpty && candidate.cropDurationSamples > 0)
          candidate,
    ]..sort((a, b) => a.cropStartSample.compareTo(b.cropStartSample));

    final kept = <KeptSegment>[];
    var cursor = 0;
    var packed = 0;
    for (final cut in cuts) {
      if (cut.cropStartSample > cursor) {
        final duration = cut.cropStartSample - cursor;
        kept.add(
          KeptSegment(
            originalStartSample: cursor,
            originalEndSample: cut.cropStartSample,
            packedStartSample: packed,
            packedEndSample: packed + duration,
          ),
        );
        packed += duration;
      }
      cursor = math.max(cursor, cut.cropEndSample);
    }
    if (cursor < frames) {
      kept.add(
        KeptSegment(
          originalStartSample: cursor,
          originalEndSample: frames,
          packedStartSample: packed,
          packedEndSample: packed + (frames - cursor),
        ),
      );
      packed += frames - cursor;
    }

    final snapshots = <RippleIntervalSnapshot>[
      for (final cut in cuts)
        RippleIntervalSnapshot(
          originalStartSample: cut.cropStartSample,
          originalEndSample: cut.cropEndSample,
          restoreInsertSample: _packedPosition(
            kept: kept,
            originalSample: cut.cropStartSample,
            packedEnd: packed,
          ),
          category: cut.category,
          restoreMode: cut.averageDbFs <= -60.0 ? 'silence-fill' : 'range-only',
          averageDbFs: cut.averageDbFs,
        ),
    ];

    final chronological = [
      for (final cut in cuts)
        RippleOperation(
          startSample: cut.cropStartSample,
          endSample: cut.cropEndSample,
          shiftSamples: -cut.cropDurationSamples,
          originalStartSample: cut.cropStartSample,
          originalEndSample: cut.cropEndSample,
          category: cut.category,
        ),
    ];

    final applied = <RippleOperation>[];
    if (applyOrder == RippleApplyOrder.reverseChronological) {
      applied.addAll(chronological.reversed);
    } else {
      var shift = 0;
      for (final op in chronological) {
        applied.add(
          RippleOperation(
            startSample: op.startSample + shift,
            endSample: op.endSample + shift,
            shiftSamples: op.shiftSamples,
            originalStartSample: op.originalStartSample,
            originalEndSample: op.originalEndSample,
            category: op.category,
          ),
        );
        shift += op.shiftSamples;
      }
    }

    // Inverse is the reverse of [applied]: insert the removed duration
    // at the original start once later-or-earlier material is back.
    final inverse = <RippleOperation>[
      for (final op in applied.reversed)
        RippleOperation(
          startSample: op.originalStartSample,
          endSample: op.originalStartSample,
          shiftSamples: op.originalEndSample - op.originalStartSample,
          originalStartSample: op.originalStartSample,
          originalEndSample: op.originalEndSample,
          category: op.category,
        ),
    ];

    return RippleDeletePlan(
      applyOrder: applyOrder,
      operations: List.unmodifiable(applied),
      inverseOperations: List.unmodifiable(inverse),
      keptSegments: List.unmodifiable(kept),
      snapshots: List.unmodifiable(snapshots),
      originalFrames: frames,
      resultFrames: packed,
      sampleRate: sampleRate,
    );
  }

  /// Sample index in the packed timeline where [originalSample] falls
  /// (a cut start maps to the packed start of the following kept span,
  /// or to the packed end if the cut is at the tail).
  static int _packedPosition({
    required List<KeptSegment> kept,
    required int originalSample,
    required int packedEnd,
  }) {
    for (final segment in kept) {
      if (originalSample <= segment.originalStartSample) {
        return segment.packedStartSample;
      }
    }
    return packedEnd;
  }

  static _WindowEnergy _windowEnergy(
    AudioBuffer buffer,
    int start,
    int length,
  ) {
    var sumSquares = 0.0;
    var peak = 0.0;
    var count = 0;
    final end = start + length;
    for (final plane in buffer.planes) {
      for (var i = start; i < end; i++) {
        final sample = plane[i];
        final abs = sample.abs();
        if (abs > peak) peak = abs;
        sumSquares += sample * sample;
        count += 1;
      }
    }
    final meanSquare = count == 0 ? 0.0 : sumSquares / count;
    final rms = math.sqrt(meanSquare);
    return _WindowEnergy(
      rmsDbFs: linearToDb(rms),
      averageDbFs: linearToDb(rms),
      peakDbFs: linearToDb(peak),
    );
  }
}

final class _RawRegion {
  const _RawRegion({
    required this.startSample,
    required this.endSample,
    required this.averageDbFs,
    required this.peakDbFs,
  });

  final int startSample;
  final int endSample;
  final double averageDbFs;
  final double peakDbFs;
}

final class _WindowEnergy {
  const _WindowEnergy({
    required this.rmsDbFs,
    required this.averageDbFs,
    required this.peakDbFs,
  });

  final double rmsDbFs;
  final double averageDbFs;
  final double peakDbFs;
}

/// Deterministic sine-plus-silence fixture used by the 6.01 tests.
final class SilenceFixtures {
  const SilenceFixtures._();

  /// A tone at [peak] with exact zero-filled ranges in [silenceRanges]
  /// (each pair is start/end in seconds, half-open).
  static AudioBuffer sineWithSilence({
    required List<(double start, double end)> silenceRanges,
    double frequencyHz = 1000,
    double peak = 0.25,
    int sampleRate = 48000,
    double seconds = 5,
    int channels = 2,
  }) {
    final frames = (sampleRate * seconds).round();
    final omega = 2 * math.pi * frequencyHz / sampleRate;
    final plane = List<double>.generate(frames, (i) {
      final t = i / sampleRate;
      for (final range in silenceRanges) {
        if (t >= range.$1 && t < range.$2) return 0.0;
      }
      return peak * math.sin(omega * i);
    });
    return AudioBuffer(
      sampleRate: sampleRate,
      planes: [for (var c = 0; c < channels; c++) List<double>.from(plane)],
    );
  }
}
