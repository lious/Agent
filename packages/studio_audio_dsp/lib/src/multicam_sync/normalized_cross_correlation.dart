/// Deterministic RMS-envelope extraction and normalized
/// cross-correlation delay estimation. Web-safe: no dart:io.
library;

import 'dart:math' as math;

import 'multicam_sync_units.dart';

/// Peak-NCC delay between a reference envelope and a secondary
/// envelope, after optional parabolic sub-hop interpolation.
final class XcorrDelayEstimate {
  const XcorrDelayEstimate({
    required this.offsetMs,
    required this.confidence,
    required this.peakCoefficient,
    required this.hasSufficientEnergy,
    this.firstHalfOffsetMs,
    this.secondHalfOffsetMs,
  });

  /// Delay of the secondary camera relative to the reference, in ms.
  ///
  /// Positive: the secondary started *later* (its events appear
  /// earlier in its own media; delay the secondary by this amount to
  /// line it up with the reference).
  final double offsetMs;

  /// `clamp(peakCoefficient, 0, 1)` after interpolation.
  final double confidence;

  /// Signed peak NCC in `[-1, 1]` (energy envelopes are expected to
  /// peak in the positive direction).
  final double peakCoefficient;

  /// False when either envelope is effectively silent after demeaning.
  final bool hasSufficientEnergy;

  /// Independent NCC offset estimated on the first half of the
  /// overlap, or `null` when the halves are too short.
  final double? firstHalfOffsetMs;

  /// Independent NCC offset estimated on the second half of the
  /// overlap, or `null` when the halves are too short.
  final double? secondHalfOffsetMs;

  /// Absolute difference between the two half-track offsets.
  double? get halfDeltaMs {
    final first = firstHalfOffsetMs;
    final second = secondHalfOffsetMs;
    if (first == null || second == null) return null;
    return (second - first).abs();
  }
}

/// Short-time RMS energy envelopes and lag-domain NCC.
final class NormalizedCrossCorrelation {
  const NormalizedCrossCorrelation();

  /// Non-overlapping short-time RMS of interleaved PCM, mixed down
  /// to mono by simple averaging. The last (possibly short) hop is
  /// included so the envelope covers the whole duration.
  List<double> extractRmsEnvelope({
    required List<double> samples,
    required int sampleRateHz,
    required int channelCount,
    required double hopMs,
  }) {
    if (sampleRateHz < multicamSampleRateHzMin ||
        sampleRateHz > multicamSampleRateHzMax) {
      throw ArgumentError.value(
        sampleRateHz,
        'sampleRateHz',
        'must be in $multicamSampleRateHzMin..$multicamSampleRateHzMax',
      );
    }
    if (channelCount < 1) {
      throw ArgumentError.value(channelCount, 'channelCount', 'must be >= 1');
    }
    requireInRange(
      hopMs,
      'hopMs',
      multicamEnvelopeHopMsMin,
      multicamEnvelopeHopMsMax,
    );
    if (samples.isEmpty) {
      throw ArgumentError.value(samples, 'samples', 'must not be empty');
    }
    if (samples.length % channelCount != 0) {
      throw ArgumentError.value(
        samples.length,
        'samples.length',
        'must be divisible by channelCount ($channelCount)',
      );
    }
    final hopFrames = math.max(
      1,
      (sampleRateHz * hopMs / 1000.0).round(),
    );
    final frameCount = samples.length ~/ channelCount;
    final envelope = <double>[];
    var start = 0;
    while (start < frameCount) {
      final end = math.min(start + hopFrames, frameCount);
      var sumSq = 0.0;
      for (var i = start; i < end; i++) {
        var mono = 0.0;
        final base = i * channelCount;
        for (var c = 0; c < channelCount; c++) {
          final sample = samples[base + c];
          if (!sample.isFinite) {
            throw ArgumentError.value(
              sample,
              'samples[${base + c}]',
              'must be finite',
            );
          }
          mono += sample;
        }
        mono /= channelCount;
        sumSq += mono * mono;
      }
      envelope.add(math.sqrt(sumSq / (end - start)));
      start += hopFrames;
    }
    return envelope;
  }

  /// Estimate the delay of [otherEnvelope] relative to
  /// [referenceEnvelope].
  ///
  /// Both envelopes must share the same [hopMs]. The search runs
  /// over integer hops in `[-maxSearchOffsetMs, +maxSearchOffsetMs]`
  /// and a 3-point parabola refines the peak by a fraction of a hop.
  XcorrDelayEstimate estimateDelay({
    required List<double> referenceEnvelope,
    required List<double> otherEnvelope,
    required double hopMs,
    required double maxSearchOffsetMs,
    bool computeHalves = true,
  }) {
    requireInRange(
      hopMs,
      'hopMs',
      multicamEnvelopeHopMsMin,
      multicamEnvelopeHopMsMax,
    );
    requireInRange(
      maxSearchOffsetMs,
      'maxSearchOffsetMs',
      multicamMaxSearchOffsetMsMin,
      multicamMaxSearchOffsetMsMax,
    );
    if (referenceEnvelope.isEmpty) {
      throw ArgumentError.value(
        referenceEnvelope,
        'referenceEnvelope',
        'must not be empty',
      );
    }
    if (otherEnvelope.isEmpty) {
      throw ArgumentError.value(
        otherEnvelope,
        'otherEnvelope',
        'must not be empty',
      );
    }
    for (var i = 0; i < referenceEnvelope.length; i++) {
      if (!referenceEnvelope[i].isFinite) {
        throw ArgumentError.value(
          referenceEnvelope[i],
          'referenceEnvelope[$i]',
          'must be finite',
        );
      }
    }
    for (var i = 0; i < otherEnvelope.length; i++) {
      if (!otherEnvelope[i].isFinite) {
        throw ArgumentError.value(
          otherEnvelope[i],
          'otherEnvelope[$i]',
          'must be finite',
        );
      }
    }

    final reference = _demeanAndNormalize(referenceEnvelope);
    final other = _demeanAndNormalize(otherEnvelope);
    final refEnergy = _sumSquares(reference);
    final otherEnergy = _sumSquares(other);
    final hasEnergy =
        refEnergy > multicamNccDenominatorEpsilon &&
        otherEnergy > multicamNccDenominatorEpsilon;
    if (!hasEnergy) {
      return const XcorrDelayEstimate(
        offsetMs: 0.0,
        confidence: 0.0,
        peakCoefficient: 0.0,
        hasSufficientEnergy: false,
      );
    }

    final peak = _searchPeak(
      reference: reference,
      other: other,
      hopMs: hopMs,
      maxSearchOffsetMs: maxSearchOffsetMs,
    );

    double? firstHalf;
    double? secondHalf;
    if (computeHalves) {
      final halves = _estimateHalves(
        reference: reference,
        other: other,
        hopMs: hopMs,
        maxSearchOffsetMs: maxSearchOffsetMs,
        fullOffsetMs: peak.offsetMs,
      );
      firstHalf = halves.$1;
      secondHalf = halves.$2;
    }

    return XcorrDelayEstimate(
      offsetMs: canonicalizeSyncDouble(peak.offsetMs, 'offsetMs'),
      confidence: canonicalizeUnitInterval(peak.confidence, 'confidence'),
      peakCoefficient: canonicalizeSyncDouble(
        peak.peakCoefficient,
        'peakCoefficient',
      ),
      hasSufficientEnergy: true,
      firstHalfOffsetMs: firstHalf == null
          ? null
          : canonicalizeSyncDouble(firstHalf, 'firstHalfOffsetMs'),
      secondHalfOffsetMs: secondHalf == null
          ? null
          : canonicalizeSyncDouble(secondHalf, 'secondHalfOffsetMs'),
    );
  }

  _Peak _searchPeak({
    required List<double> reference,
    required List<double> other,
    required double hopMs,
    required double maxSearchOffsetMs,
  }) {
    final maxLag = (maxSearchOffsetMs / hopMs).floor();
    if (maxLag < 0) {
      throw ArgumentError.value(
        maxSearchOffsetMs,
        'maxSearchOffsetMs',
        'must cover at least one hop',
      );
    }
    final width = 2 * maxLag + 1;
    final corrs = List<double>.filled(width, 0.0);
    var bestIndex = 0;
    var bestCorr = -2.0;
    for (var lag = -maxLag; lag <= maxLag; lag++) {
      final coeff = _nccAt(reference, other, lag);
      final index = lag + maxLag;
      corrs[index] = coeff;
      if (coeff > bestCorr) {
        bestCorr = coeff;
        bestIndex = index;
      }
    }
    if (bestCorr == -2.0) {
      return const _Peak(
        offsetMs: 0.0,
        confidence: 0.0,
        peakCoefficient: 0.0,
      );
    }
    final interpolatedIndex = _parabolicPeak(corrs, bestIndex);
    final lagHops = interpolatedIndex - maxLag;
    final coefficient = bestIndex == interpolatedIndex.round()
        ? bestCorr
        : _interpolateCoefficient(corrs, interpolatedIndex);
    final clamped = coefficient < 0
        ? 0.0
        : (coefficient > 1 ? 1.0 : coefficient);
    return _Peak(
      offsetMs: lagHops * hopMs,
      confidence: clamped,
      peakCoefficient: coefficient,
    );
  }

  (double?, double?) _estimateHalves({
    required List<double> reference,
    required List<double> other,
    required double hopMs,
    required double maxSearchOffsetMs,
    required double fullOffsetMs,
  }) {
    final lagHops = (fullOffsetMs / hopMs).round();
    // Overlap under the full-file lag: ref[i] vs other[i - lag].
    final start = lagHops > 0 ? lagHops : 0;
    final end = math.min(reference.length, other.length + lagHops);
    final overlap = end - start;
    // Each half needs a usable NCC window plus search room.
    final minHalf = math.max(multicamMinNccOverlapHops * 3, 40);
    if (overlap < minHalf * 2) return (null, null);
    final mid = start + overlap ~/ 2;
    final firstRef = reference.sublist(start, mid);
    final firstOtherStart = start - lagHops;
    final firstOtherEnd = mid - lagHops;
    if (firstOtherStart < 0 || firstOtherEnd > other.length) {
      return (null, null);
    }
    final firstOther = other.sublist(firstOtherStart, firstOtherEnd);
    final secondRef = reference.sublist(mid, end);
    final secondOtherStart = mid - lagHops;
    final secondOtherEnd = end - lagHops;
    if (secondOtherStart < 0 || secondOtherEnd > other.length) {
      return (null, null);
    }
    final secondOther = other.sublist(secondOtherStart, secondOtherEnd);
    if (firstRef.length < minHalf || secondRef.length < minHalf) {
      return (null, null);
    }
    // Search around 0 because the slices are already pre-aligned.
    final halfSearch = math.min(maxSearchOffsetMs, 500.0);
    if (halfSearch < hopMs) return (null, null);
    final first = _searchPeak(
      reference: firstRef,
      other: firstOther,
      hopMs: hopMs,
      maxSearchOffsetMs: halfSearch,
    );
    final second = _searchPeak(
      reference: secondRef,
      other: secondOther,
      hopMs: hopMs,
      maxSearchOffsetMs: halfSearch,
    );
    return (fullOffsetMs + first.offsetMs, fullOffsetMs + second.offsetMs);
  }
}

final class _Peak {
  const _Peak({
    required this.offsetMs,
    required this.confidence,
    required this.peakCoefficient,
  });

  final double offsetMs;
  final double confidence;
  final double peakCoefficient;
}

List<double> _demeanAndNormalize(List<double> input) {
  if (input.isEmpty) return const <double>[];
  var sum = 0.0;
  for (final value in input) {
    sum += value;
  }
  final mean = sum / input.length;
  final demeaned = List<double>.generate(
    input.length,
    (i) => input[i] - mean,
    growable: false,
  );
  final norm = math.sqrt(_sumSquares(demeaned));
  if (norm <= math.sqrt(multicamNccDenominatorEpsilon)) {
    return demeaned;
  }
  for (var i = 0; i < demeaned.length; i++) {
    demeaned[i] /= norm;
  }
  return demeaned;
}

double _sumSquares(List<double> input) {
  var sum = 0.0;
  for (final value in input) {
    sum += value * value;
  }
  return sum;
}

/// NCC at integer hop lag [lag], pairing `reference[i]` with
/// `other[i - lag]`. A positive lag means the other camera's events
/// appear earlier in its envelope (it started later).
double _nccAt(List<double> reference, List<double> other, int lag) {
  final start = lag > 0 ? lag : 0;
  final end = math.min(reference.length, other.length + lag);
  final count = end - start;
  if (count < multicamMinNccOverlapHops) return 0.0;
  var dot = 0.0;
  var refEnergy = 0.0;
  var otherEnergy = 0.0;
  for (var i = start; i < end; i++) {
    final ref = reference[i];
    final sample = other[i - lag];
    dot += ref * sample;
    refEnergy += ref * ref;
    otherEnergy += sample * sample;
  }
  final denom =
      math.sqrt(refEnergy) * math.sqrt(otherEnergy) +
      multicamNccDenominatorEpsilon;
  return dot / denom;
}

double _parabolicPeak(List<double> values, int peakIndex) {
  if (peakIndex <= 0 || peakIndex >= values.length - 1) {
    return peakIndex.toDouble();
  }
  final y1 = values[peakIndex - 1];
  final y2 = values[peakIndex];
  final y3 = values[peakIndex + 1];
  final denom = y1 - 2 * y2 + y3;
  if (denom.abs() <= multicamNccDenominatorEpsilon || denom >= 0) {
    return peakIndex.toDouble();
  }
  var delta = 0.5 * (y1 - y3) / denom;
  if (delta > 1) delta = 1;
  if (delta < -1) delta = -1;
  return peakIndex + delta;
}

double _interpolateCoefficient(List<double> values, double index) {
  if (index <= 0) return values.first;
  if (index >= values.length - 1) return values.last;
  final lo = index.floor();
  final frac = index - lo;
  return values[lo] * (1 - frac) + values[lo + 1] * frac;
}
