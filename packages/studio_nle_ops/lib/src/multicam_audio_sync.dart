/// Pure-Dart multicam audio alignment. No dart:io.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

/// Why a candidate track could not be aligned with high confidence.
enum MulticamAudioSyncStatus {
  /// Peak normalized cross-correlation is usable.
  aligned,

  /// Reference or candidate is silent (near-zero energy).
  silent,

  /// A buffer is shorter than the minimum correlation window.
  tooShort,

  /// Best peak is below the correlation floor.
  noCorrelation,
}

/// Alignment of one candidate track against the reference.
final class MulticamAudioSyncHit {
  const MulticamAudioSyncHit({
    required this.trackId,
    required this.sampleOffset,
    required this.seconds,
    required this.confidence,
    required this.status,
  });

  final String trackId;

  /// Positive: [trackId] lags the reference (the candidate is a delayed
  /// copy). Negative: the candidate leads the reference.
  final int sampleOffset;
  final double seconds;

  /// Peak normalized cross-correlation in `0..1`.
  final double confidence;
  final MulticamAudioSyncStatus status;
}

/// Deterministic PCM delay estimator based on time-domain normalized
/// cross-correlation. Web-safe: no dart:io, no FFI, no native FFT.
final class MulticamAudioSync {
  const MulticamAudioSync({
    this.sampleRate = 48000,
    this.maxOffsetSeconds = 1.0,
    this.minSamples = 8,
    this.silenceRms = 1e-7,
    this.correlationFloor = 0.2,
  }) : assert(sampleRate > 0),
       assert(maxOffsetSeconds > 0),
       assert(minSamples > 0);

  final int sampleRate;
  final double maxOffsetSeconds;
  final int minSamples;
  final double silenceRms;
  final double correlationFloor;

  /// Align each candidate against [reference].
  ///
  /// [maxOffsetSamples] overrides [maxOffsetSeconds] when provided.
  /// Throws [StudioException] for a non-positive sample rate or an empty
  /// candidate map; short, silent, or uncorrelated buffers return a
  /// deterministic [MulticamAudioSyncHit] instead of throwing.
  List<MulticamAudioSyncHit> align({
    required List<double> reference,
    required Map<String, List<double>> tracks,
    int? sampleRate,
    int? maxOffsetSamples,
  }) {
    final rate = sampleRate ?? this.sampleRate;
    if (rate <= 0) {
      throw const StudioException('RATE_NOT_POSITIVE', 'multicam-sync');
    }
    if (tracks.isEmpty) {
      throw const StudioException('CLIP_NOT_FOUND', 'multicam-sync');
    }
    final maxLag = maxOffsetSamples ??
        math.max(1, (maxOffsetSeconds * rate).floor());
    final ids = tracks.keys.toList()..sort();
    return [
      for (final id in ids)
        _alignOne(
          trackId: id,
          reference: reference,
          candidate: tracks[id]!,
          rate: rate,
          maxLag: maxLag,
        ),
    ];
  }

  MulticamAudioSyncHit _alignOne({
    required String trackId,
    required List<double> reference,
    required List<double> candidate,
    required int rate,
    required int maxLag,
  }) {
    MulticamAudioSyncHit hit(
      MulticamAudioSyncStatus status, {
      int offset = 0,
      double confidence = 0,
    }) {
      return MulticamAudioSyncHit(
        trackId: trackId,
        sampleOffset: offset,
        seconds: offset / rate,
        confidence: confidence,
        status: status,
      );
    }

    if (reference.length < minSamples || candidate.length < minSamples) {
      return hit(MulticamAudioSyncStatus.tooShort);
    }
    final refRms = _rms(reference);
    final candRms = _rms(candidate);
    if (refRms <= silenceRms || candRms <= silenceRms) {
      return hit(MulticamAudioSyncStatus.silent);
    }

    // xcorr(ref, cand)[lag] = sum_t ref[t] * cand[t + lag]
    // If cand is ref delayed by d (cand[t] == ref[t - d]), the peak is at +d.
    var bestLag = 0;
    var bestScore = -2.0;
    final limit = math.max(1, maxLag);
    const epsilon = 1e-9;
    for (var lag = -limit; lag <= limit; lag++) {
      final score = _ncc(reference, candidate, lag);
      final stronger = score > bestScore + epsilon;
      final tiedCloser = (score - bestScore).abs() <= epsilon &&
          (lag.abs() < bestLag.abs() ||
              (lag.abs() == bestLag.abs() && lag < bestLag));
      if (stronger || tiedCloser) {
        bestScore = score;
        bestLag = lag;
      }
    }

    final confidence = bestScore < 0 ? 0.0 : (bestScore > 1 ? 1.0 : bestScore);
    if (confidence < correlationFloor) {
      return hit(
        MulticamAudioSyncStatus.noCorrelation,
        offset: bestLag,
        confidence: confidence,
      );
    }
    return hit(
      MulticamAudioSyncStatus.aligned,
      offset: bestLag,
      confidence: confidence,
    );
  }

  static double _rms(List<double> samples) {
    var acc = 0.0;
    for (final s in samples) {
      acc += s * s;
    }
    return math.sqrt(acc / samples.length);
  }

  /// Normalized cross-correlation at a single lag. Returns 0 when the
  /// overlap is empty or a side has zero energy on the overlap.
  static double _ncc(List<double> ref, List<double> cand, int lag) {
    // Overlap: t in ref, t+lag in cand.
    final start = lag < 0 ? -lag : 0;
    final end = math.min(ref.length, cand.length - lag);
    final count = end - start;
    if (count <= 0) return 0;
    var dot = 0.0;
    var refEnergy = 0.0;
    var candEnergy = 0.0;
    for (var t = start; t < end; t++) {
      final a = ref[t];
      final b = cand[t + lag];
      dot += a * b;
      refEnergy += a * a;
      candEnergy += b * b;
    }
    if (refEnergy <= 0 || candEnergy <= 0) return 0;
    return dot / math.sqrt(refEnergy * candEnergy);
  }
}
