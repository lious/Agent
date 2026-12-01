/// Deterministic true-peak lookahead limiter. Delay is compensated
/// so the output length matches the input (error ≤ 1 sample). This
/// node is not enabled on the default export path.
library;

import 'dart:math' as math;

import 'buffer.dart';
import 'true_peak.dart';

final class LimiterTrace {
  const LimiterTrace({
    required this.gainReductionDb,
    required this.maxGainReductionDb,
    required this.delaySamples,
    required this.outputTruePeakLinear,
  });

  final List<double> gainReductionDb;
  final double maxGainReductionDb;
  final int delaySamples;
  final double outputTruePeakLinear;
}

final class TruePeakLimiterNode {
  TruePeakLimiterNode({
    this.lookaheadSamples = 256,
    this.releaseSeconds = 0.100,
    this.ceilingDbTp = -1.0,
    this.safetyMarginDb = 0.15,
    TruePeakEstimator? truePeak,
  }) : truePeak = truePeak ?? TruePeakEstimator();

  final int lookaheadSamples;
  final double releaseSeconds;
  final double ceilingDbTp;
  final double safetyMarginDb;
  final TruePeakEstimator truePeak;

  bool get v024Claimed => false;
  bool get i060Claimed => false;
  bool get advancedDspQualified => false;
  bool get defaultExportUsesLimiter => false;
  bool get previewUsesExportAlgorithm => true;

  double get internalCeilingDbTp => ceilingDbTp - safetyMarginDb;
  double get internalCeilingLinear =>
      math.pow(10, internalCeilingDbTp / 20).toDouble();

  /// Process [input] and return a delay-compensated buffer of the
  /// same length (≤ 1 sample difference) plus a gain-reduction trace.
  (AudioBuffer, LimiterTrace) process(
    AudioBuffer input, {
    double ceilingDbTp = -1.0,
  }) {
    final ceilingLin = math.pow(10, (ceilingDbTp - safetyMarginDb) / 20);
    final delay = lookaheadSamples;
    final releaseCoeff = math.exp(
      -1.0 / math.max(1, releaseSeconds * input.sampleRate),
    );
    final frames = input.frames;
    final outPlanes = [
      for (var c = 0; c < input.channels; c++) List<double>.filled(frames, 0),
    ];
    final gr = List<double>.filled(frames, 0);
    // Instant-attack envelope: peakAhead[i] already looks [i, i+delay]
    // ahead, so the audio path stays time-aligned (length error 0).
    final peakAhead = _lookaheadPeakEnvelope(input, delay);
    var envelope = 1.0;
    var maxGr = 0.0;
    for (var i = 0; i < frames; i++) {
      final required = math.min(
        1.0,
        ceilingLin / math.max(peakAhead[i], 1e-12),
      );
      if (required < envelope) {
        envelope = required;
      } else {
        envelope = required + (envelope - required) * releaseCoeff;
      }
      final reduction = envelope < 1.0
          ? -20 * math.log(envelope) / math.ln10
          : 0.0;
      gr[i] = reduction;
      if (reduction > maxGr) maxGr = reduction;
      for (var c = 0; c < input.channels; c++) {
        final y = input.planes[c][i] * envelope;
        outPlanes[c][i] = y.isFinite ? y : 0.0;
      }
    }
    // A first pass can still grow inter-sample overshoot (Gibbs on
    // steps). A constant make-down is linear in true-peak dB and
    // brings the official 4× measurement to the user ceiling.
    var outputTp = truePeak.peakLinearBuffer(outPlanes);
    final measuredDb = TruePeakEstimator.toDbTp(outputTp);
    if (measuredDb.isFinite && measuredDb > ceilingDbTp) {
      final extraDb = measuredDb - ceilingDbTp;
      final extraLin = math.pow(10, -extraDb / 20).toDouble();
      for (final plane in outPlanes) {
        for (var i = 0; i < plane.length; i++) {
          plane[i] *= extraLin;
        }
      }
      for (var i = 0; i < gr.length; i++) {
        gr[i] += extraDb;
      }
      maxGr += extraDb;
      outputTp = truePeak.peakLinearBuffer(outPlanes);
    }
    final output = AudioBuffer(sampleRate: input.sampleRate, planes: outPlanes);
    return (
      output,
      LimiterTrace(
        gainReductionDb: gr,
        maxGainReductionDb: maxGr,
        delaySamples: delay,
        outputTruePeakLinear: outputTp,
      ),
    );
  }

  /// For each input index n, the peak that the limiter must respect
  /// when *outputting* sample n (i.e. the max true-peak in [n, n+delay]).
  List<double> _lookaheadPeakEnvelope(AudioBuffer input, int delay) {
    final frames = input.frames;
    final instant = List<double>.filled(frames + delay + 1, 0);
    final taps = TruePeakEstimator.tapsPerPhase;
    for (var n = 0; n < frames; n++) {
      var peak = 0.0;
      for (var c = 0; c < input.channels; c++) {
        final plane = input.planes[c];
        final x = plane[n].abs();
        if (x > peak) peak = x;
        for (final phase in truePeak.phases) {
          var acc = 0.0;
          for (var tap = 0; tap < taps; tap++) {
            final index = n - tap;
            acc += phase[tap] * (index >= 0 ? plane[index] : 0.0);
          }
          final abs = acc.abs();
          if (abs > peak) peak = abs;
        }
      }
      instant[n] = peak;
    }
    return _windowMax(instant, frames, delay);
  }

  static List<double> _windowMax(List<double> instant, int frames, int delay) {
    final ahead = List<double>.filled(frames + delay + 1, 0);
    final deque = <int>[];
    var right = -1;
    for (var n = 0; n <= frames + delay; n++) {
      final windowRight = n + delay < frames ? n + delay : frames - 1;
      while (right < windowRight) {
        right += 1;
        if (right >= 0 && right < frames) {
          while (deque.isNotEmpty && instant[deque.last] <= instant[right]) {
            deque.removeLast();
          }
          deque.add(right);
        }
      }
      final left = n;
      while (deque.isNotEmpty && deque.first < left) {
        deque.removeAt(0);
      }
      ahead[n] = deque.isEmpty ? 0.0 : instant[deque.first];
    }
    return ahead;
  }
}
