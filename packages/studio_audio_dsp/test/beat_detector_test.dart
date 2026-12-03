import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

AudioBuffer impulseTrain({
  required double bpm,
  required int sampleRate,
  required double seconds,
  double startSeconds = 0.5,
  int pulseSamples = 32,
}) {
  final frames = (sampleRate * seconds).round();
  final plane = List<double>.filled(frames, 0);
  final interval = 60.0 / bpm;
  var t = startSeconds;
  while (t + pulseSamples / sampleRate < seconds) {
    final start = (t * sampleRate).round();
    for (var i = 0; i < pulseSamples && start + i < frames; i++) {
      // Short decaying click plus a mid burst so spectral flux sees it.
      final env = 1 - i / pulseSamples;
      plane[start + i] =
          0.95 * env * math.sin(2 * math.pi * 200 * i / sampleRate);
    }
    t += interval;
  }
  return AudioBuffer.stereo(
    plane,
    List<double>.from(plane),
    sampleRate: sampleRate,
  );
}

List<double> expectedTimes({
  required double bpm,
  required double seconds,
  double startSeconds = 0.5,
}) {
  final interval = 60.0 / bpm;
  final times = <double>[];
  var t = startSeconds;
  while (t < seconds - 0.05) {
    times.add(t);
    t += interval;
  }
  return times;
}

void expectBeatsNear(
  List<BeatMarker> markers,
  List<double> expected, {
  double tol = 0.03,
}) {
  expect(markers, isNotEmpty);
  var matched = 0;
  for (final time in expected) {
    final hit = markers.any((m) => (m.timeSeconds - time).abs() <= tol);
    if (hit) matched++;
  }
  expect(
    matched / expected.length,
    greaterThanOrEqualTo(0.8),
    reason:
        'matched $matched/${expected.length}; got ${[for (final m in markers) m.timeSeconds.toStringAsFixed(3)]}',
  );
  // No dense false positives in the middle of the grid.
  final extras = markers.where((m) {
    return expected.every((time) => (m.timeSeconds - time).abs() > tol);
  }).length;
  expect(extras, lessThanOrEqualTo((expected.length * 0.25).ceil()));
  for (final marker in markers) {
    expect(marker.confidence, inInclusiveRange(0, 1));
    expect(marker.strength, greaterThan(0));
  }
}

void main() {
  test('120 BPM impulse train at 48 kHz is detected accurately', () {
    const sr = 48000;
    const bpm = 120.0;
    const seconds = 4.0;
    final buffer = impulseTrain(bpm: bpm, sampleRate: sr, seconds: seconds);
    final markers = BeatMarkerDetector().detect(buffer);
    expectBeatsNear(markers, expectedTimes(bpm: bpm, seconds: seconds));
    // Same buffer is bit-identical / value-identical.
    final again = BeatMarkerDetector().detect(buffer);
    expect(again.length, markers.length);
    for (var i = 0; i < markers.length; i++) {
      expect(again[i].timeSeconds, markers[i].timeSeconds);
      expect(again[i].sampleIndex, markers[i].sampleIndex);
      expect(again[i].strength, markers[i].strength);
      expect(again[i].confidence, markers[i].confidence);
    }
  });

  test('90 BPM impulse train at 44.1 kHz is also detected', () {
    const sr = 44100;
    const bpm = 90.0;
    const seconds = 5.0;
    final buffer = impulseTrain(
      bpm: bpm,
      sampleRate: sr,
      seconds: seconds,
      pulseSamples: 48,
    );
    final markers = BeatMarkerDetector(minIntervalSeconds: 0.3).detect(buffer);
    expectBeatsNear(
      markers,
      expectedTimes(bpm: bpm, seconds: seconds),
      tol: 0.04,
    );
  });

  test('silence, short buffers and constant DC yield no markers', () {
    final detector = BeatMarkerDetector();
    expect(detector.detect(GoldenSignals.silence(seconds: 1)).isEmpty, isTrue);
    expect(
      detector
          .detect(AudioBuffer.silence(sampleRate: 48000, frames: 64))
          .isEmpty,
      isTrue,
    );
    final dc = AudioBuffer.stereo(
      List<double>.filled(48000, 0.4),
      List<double>.filled(48000, 0.4),
      sampleRate: 48000,
    );
    expect(detector.detect(dc).isEmpty, isTrue);
  });

  test('illegal window or hop is rejected', () {
    expect(
      () => BeatMarkerDetector(windowSize: 1000),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatMarkerDetector(hopSize: 0),
      throwsA(isA<StudioException>()),
    );
  });

  test('markers carry consistent sample indices for the buffer rate', () {
    const sr = 48000;
    final buffer = impulseTrain(bpm: 120, sampleRate: sr, seconds: 3);
    final markers = BeatMarkerDetector().detect(buffer);
    expect(markers, isNotEmpty);
    for (final marker in markers) {
      expect(marker.sampleIndex, closeTo(marker.timeSeconds * sr, 0.51));
      expect(marker.sampleIndex, inInclusiveRange(0, buffer.frames - 1));
    }
  });
}
