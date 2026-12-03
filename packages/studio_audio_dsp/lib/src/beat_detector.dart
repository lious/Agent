/// Deterministic beat-marker detector based on spectral flux.
/// Pure Dart, web-safe: no dart:io.
///
/// A Hann-windowed radix-2 FFT is taken every [hopSize] samples; the
/// half-spectrum magnitude is differenced against the previous frame
/// (rectified spectral flux). Peaks above an adaptive local-median
/// threshold, separated by at least [minIntervalSeconds], become beat
/// markers with a time in seconds, a sample index, a flux strength,
/// and a 0..1 confidence.
///
/// Silence, constant DC, buffers shorter than one window, and
/// non-finite-free [AudioBuffer] construction failures are handled
/// without inventing beats. Repeated runs on the same buffer are
/// bit-identical.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'buffer.dart';
import 'codes.dart';
import 'dsp_math.dart';
import 'fft.dart';

final class BeatMarker {
  const BeatMarker({
    required this.timeSeconds,
    required this.sampleIndex,
    required this.strength,
    required this.confidence,
  });

  final double timeSeconds;
  final int sampleIndex;
  final double strength;
  final double confidence;
}

final class BeatMarkerDetector {
  BeatMarkerDetector({
    this.windowSize = 1024,
    this.hopSize = 256,
    this.thresholdMultiplier = 1.5,
    this.minIntervalSeconds = 0.2,
    this.medianRadiusSeconds = 0.2,
    this.silenceRms = 1e-6,
    this.dcVariance = 1e-10,
  }) {
    if (windowSize < 16 || (windowSize & (windowSize - 1)) != 0) {
      throw const StudioException(dspUnsupportedLayout, 'beat.windowSize');
    }
    if (hopSize <= 0 || hopSize > windowSize) {
      throw const StudioException(dspUnsupportedLayout, 'beat.hopSize');
    }
    if (!thresholdMultiplier.isFinite || thresholdMultiplier <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'beat.threshold');
    }
    if (!minIntervalSeconds.isFinite || minIntervalSeconds < 0) {
      throw const StudioException(dspUnsupportedLayout, 'beat.minInterval');
    }
    if (!medianRadiusSeconds.isFinite || medianRadiusSeconds < 0) {
      throw const StudioException(dspUnsupportedLayout, 'beat.medianRadius');
    }
  }

  final int windowSize;
  final int hopSize;
  final double thresholdMultiplier;
  final double minIntervalSeconds;
  final double medianRadiusSeconds;
  final double silenceRms;
  final double dcVariance;

  List<BeatMarker> detect(AudioBuffer buffer) {
    if (buffer.sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'beat.sampleRate');
    }
    if (buffer.frames < windowSize) return const [];

    final mono = _downmix(buffer);
    if (_isSilentOrDc(mono)) return const [];

    final flux = _spectralFlux(mono);
    if (flux.isEmpty) return const [];
    return _pickPeaks(flux, buffer.sampleRate);
  }

  static List<double> _downmix(AudioBuffer buffer) {
    final frames = buffer.frames;
    final mono = List<double>.filled(frames, 0);
    final scale = 1.0 / buffer.channels;
    for (var c = 0; c < buffer.channels; c++) {
      final plane = buffer.planes[c];
      for (var i = 0; i < frames; i++) {
        mono[i] += plane[i] * scale;
      }
    }
    return mono;
  }

  bool _isSilentOrDc(List<double> mono) {
    var sum = 0.0;
    var sumSq = 0.0;
    for (final sample in mono) {
      sum += sample;
      sumSq += sample * sample;
    }
    final n = mono.length.toDouble();
    final mean = sum / n;
    final rms = math.sqrt(sumSq / n);
    final variance = math.max(0.0, sumSq / n - mean * mean);
    return rms < silenceRms || variance < dcVariance;
  }

  List<({int sampleIndex, double flux})> _spectralFlux(List<double> mono) {
    final n = windowSize;
    final hann = List<double>.generate(
      n,
      (i) => 0.5 * (1 - math.cos(2 * math.pi * i / (n - 1))),
    );
    final prev = List<double>.filled(n ~/ 2 + 1, 0);
    var havePrev = false;
    final frames = <({int sampleIndex, double flux})>[];
    for (var start = 0; start + n <= mono.length; start += hopSize) {
      final re = List<double>.filled(n, 0);
      final im = List<double>.filled(n, 0);
      for (var i = 0; i < n; i++) {
        re[i] = mono[start + i] * hann[i];
      }
      Radix2Fft.forward(re, im);
      final bins = n ~/ 2 + 1;
      var flux = 0.0;
      for (var k = 0; k < bins; k++) {
        final mag = math.sqrt(re[k] * re[k] + im[k] * im[k]);
        if (havePrev) {
          final delta = mag - prev[k];
          if (delta > 0) flux += delta;
        }
        prev[k] = mag;
      }
      havePrev = true;
      // Time-stamp the centre of the window. The first flux value is
      // the "start-up" frame against a zero previous spectrum and is
      // kept only as a precursor — peak picking skips index 0.
      final centre = start + n ~/ 2;
      frames.add((sampleIndex: centre, flux: finiteOrZero(flux)));
    }
    return frames;
  }

  List<BeatMarker> _pickPeaks(
    List<({int sampleIndex, double flux})> frames,
    int sampleRate,
  ) {
    final radius = math.max(
      1,
      (medianRadiusSeconds * sampleRate / hopSize).round(),
    );
    final fluxes = [for (final frame in frames) frame.flux];
    var maxFlux = 0.0;
    for (final value in fluxes) {
      if (value > maxFlux) maxFlux = value;
    }
    if (maxFlux <= 0) return const [];

    final candidates = <BeatMarker>[];
    for (var i = 1; i < frames.length - 1; i++) {
      final value = fluxes[i];
      if (value < fluxes[i - 1] || value < fluxes[i + 1]) continue;
      final lo = math.max(0, i - radius);
      final hi = math.min(fluxes.length, i + radius + 1);
      final window = fluxes.sublist(lo, hi)..sort();
      final median = window[window.length ~/ 2];
      final threshold = thresholdMultiplier * math.max(median, maxFlux * 1e-6);
      if (value < threshold) continue;
      final time = frames[i].sampleIndex / sampleRate;
      candidates.add(
        BeatMarker(
          timeSeconds: time,
          sampleIndex: frames[i].sampleIndex,
          strength: value,
          confidence: clampDouble(value / maxFlux, 0, 1),
        ),
      );
    }

    final minSamples = math.max(1, (minIntervalSeconds * sampleRate).round());
    candidates.sort((a, b) => b.strength.compareTo(a.strength));
    final kept = <BeatMarker>[];
    for (final candidate in candidates) {
      final conflict = kept.any(
        (other) =>
            (candidate.sampleIndex - other.sampleIndex).abs() < minSamples,
      );
      if (!conflict) kept.add(candidate);
    }
    kept.sort((a, b) => a.sampleIndex.compareTo(b.sampleIndex));
    return kept;
  }
}
