/// Deterministic synthesized golden signals for the loudness / limiter
/// tests. No files, no I/O, no time-based seeds.
library;

import 'dart:math' as math;

import 'buffer.dart';

final class GoldenSignals {
  const GoldenSignals();

  static AudioBuffer sine({
    required double frequencyHz,
    required double peak,
    required int sampleRate,
    required double seconds,
    int channels = 2,
    double phase = 0,
  }) {
    final frames = (sampleRate * seconds).round();
    final omega = 2 * math.pi * frequencyHz / sampleRate;
    final plane = [
      for (var i = 0; i < frames; i++) peak * math.sin(omega * i + phase),
    ];
    return AudioBuffer(
      sampleRate: sampleRate,
      planes: [for (var c = 0; c < channels; c++) List<double>.from(plane)],
    );
  }

  /// 1 kHz calibration sine at −20 dBFS peak, in-phase stereo.
  static AudioBuffer calibrationSine20dB({
    int sampleRate = 48000,
    double seconds = 5,
  }) {
    return sine(
      frequencyHz: 1000,
      peak: math.pow(10, -20 / 20).toDouble(),
      sampleRate: sampleRate,
      seconds: seconds,
    );
  }

  /// Official EBU Tech 3341-style 1 kHz at −23 dBFS peak.
  static AudioBuffer calibrationSine23dB({
    int sampleRate = 48000,
    double seconds = 5,
  }) {
    return sine(
      frequencyHz: 1000,
      peak: math.pow(10, -23 / 20).toDouble(),
      sampleRate: sampleRate,
      seconds: seconds,
    );
  }

  static AudioBuffer silence({
    int sampleRate = 48000,
    double seconds = 1,
    int channels = 2,
  }) {
    return AudioBuffer.silence(
      sampleRate: sampleRate,
      frames: (sampleRate * seconds).round(),
      channels: channels,
    );
  }

  /// Loud multi-tone mix that exceeds 0 dBFS at the sample peak.
  static AudioBuffer hotMultiTone({
    int sampleRate = 48000,
    double seconds = 3.5,
  }) {
    final frames = (sampleRate * seconds).round();
    double at(int i, double hz, double peak, double phase) =>
        peak * math.sin(2 * math.pi * hz * i / sampleRate + phase);
    final left = [
      for (var i = 0; i < frames; i++)
        at(i, 220, 0.8, 0) + at(i, 660, 0.7, 0.2) + at(i, 3000, 0.6, 0.4),
    ];
    final right = [
      for (var i = 0; i < frames; i++)
        at(i, 220, 0.75, 0.1) + at(i, 880, 0.7, 0.3) + at(i, 5000, 0.65, 0.5),
    ];
    return AudioBuffer.stereo(left, right, sampleRate: sampleRate);
  }

  /// Adjacent-sample pair designed to produce an inter-sample peak
  /// above the sample peak, plus a high-frequency full-scale sine.
  static AudioBuffer interSamplePeak({int sampleRate = 48000}) {
    final frames = sampleRate; // 1 s
    final freq = 18000.0;
    final peak = 0.99;
    final omega = 2 * math.pi * freq / sampleRate;
    final plane = [
      for (var i = 0; i < frames; i++) peak * math.sin(omega * i),
    ];
    // A two-sample pulse in the middle also stresses the interpolator.
    final mid = frames ~/ 2;
    plane[mid] = 0.95;
    plane[mid + 1] = 0.95;
    return AudioBuffer.stereo(plane, List<double>.from(plane), sampleRate: sampleRate);
  }

  /// Clipped step / hard-clipped sine for limiter ceiling tests.
  static AudioBuffer clippedStep({
    int sampleRate = 48000,
    double seconds = 1,
  }) {
    final frames = (sampleRate * seconds).round();
    final plane = [
      for (var i = 0; i < frames; i++) i < frames ~/ 8 ? 0.0 : 1.5,
    ];
    return AudioBuffer.stereo(plane, List<double>.from(plane), sampleRate: sampleRate);
  }

  /// Unit impulse / short pulse for lookahead and flush checks.
  static AudioBuffer impulsePulse({
    int sampleRate = 48000,
    double seconds = 0.5,
    double amplitude = 1.5,
    int pulseAt = 1024,
  }) {
    final frames = (sampleRate * seconds).round();
    final plane = List<double>.filled(frames, 0.0);
    final index = pulseAt.clamp(0, frames - 1);
    plane[index] = amplitude;
    if (index + 1 < frames) plane[index + 1] = amplitude * 0.5;
    return AudioBuffer.stereo(
      plane,
      List<double>.from(plane),
      sampleRate: sampleRate,
    );
  }

  /// Periodic speech-like bursts of a mid-band mix with quiet gaps,
  /// used to exercise absolute / relative gating.
  static AudioBuffer speechLikeBurst({
    int sampleRate = 48000,
    double seconds = 5,
  }) {
    final frames = (sampleRate * seconds).round();
    final plane = List<double>.generate(frames, (i) {
      final t = i / sampleRate;
      final cycle = t % 1.0;
      final envelope = cycle < 0.25 ? 0.4 : (cycle < 0.30 ? 0.4 * (0.30 - cycle) / 0.05 : 0.003);
      return envelope *
          (math.sin(2 * math.pi * 180 * t) +
              0.6 * math.sin(2 * math.pi * 900 * t) +
              0.3 * math.sin(2 * math.pi * 2400 * t));
    });
    return AudioBuffer.stereo(plane, List<double>.from(plane), sampleRate: sampleRate);
  }
}
