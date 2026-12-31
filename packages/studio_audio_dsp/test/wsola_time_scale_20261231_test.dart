import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

Float32List _sineStereo({
  required int frames,
  required int sampleRate,
  required double freqL,
  required double freqR,
  double ampL = 0.5,
  double ampR = 0.4,
}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final t = i / sampleRate;
    out[i * 2] = ampL * math.sin(2.0 * math.pi * freqL * t);
    out[i * 2 + 1] = ampR * math.sin(2.0 * math.pi * freqR * t);
  }
  return out;
}

/// Estimates dominant frequency in Hz around [minHz, maxHz] via coarse+fine DFT.
double _dominantFreqHz(
  Float32List interleaved, {
  required int channel,
  required int sampleRate,
  double minHz = 200.0,
  double maxHz = 1000.0,
}) {
  final frames = interleaved.length ~/ 2;
  // Use middle 80% to avoid edge fade transients.
  final start = (frames * 0.1).floor();
  final end = (frames * 0.9).ceil();
  final len = end - start;

  double magAt(double freq) {
    final omega = 2.0 * math.pi * freq / sampleRate;
    var re = 0.0;
    var im = 0.0;
    for (var i = 0; i < len; i++) {
      final s = interleaved[(start + i) * 2 + channel];
      final angle = omega * i;
      re += s * math.cos(angle);
      im -= s * math.sin(angle);
    }
    return re * re + im * im;
  }

  var bestFreq = minHz;
  var bestMag = -1.0;
  for (var f = minHz; f <= maxHz; f += 4.0) {
    final m = magAt(f);
    if (m > bestMag) {
      bestMag = m;
      bestFreq = f;
    }
  }
  var fineBest = bestFreq;
  var fineMag = bestMag;
  for (var f = bestFreq - 4.0; f <= bestFreq + 4.0; f += 0.25) {
    final m = magAt(f);
    if (m > fineMag) {
      fineMag = m;
      fineBest = f;
    }
  }
  return fineBest;
}

void main() {
  group('T1: WSOLA pitch preservation, exact length, determinism & stereo phase lock', () {
    const sr = 48000;
    const freq = 440.0;

    for (final rate in [0.5, 2.0, 0.25, 4.0]) {
      test('440 Hz sine at ${rate}x preserves dominant pitch within 2% and exact destFrames', () {
        // Choose enough source frames so both srcFrames and destFrames >= 0.25s.
        final destFrames = (sr * 0.25).round(); // 12000 frames
        final srcFrames = (destFrames * rate).round();
        final src = _sineStereo(
          frames: srcFrames,
          sampleRate: sr,
          freqL: freq,
          freqR: freq,
        );

        final out = wsolaTimeScaleStereoPcm(
          source: src,
          destFrames: destFrames,
          sampleRate: sr,
        );
        expect(out.length, destFrames * 2);
        for (final v in out) {
          expect(v.isFinite, isTrue);
        }

        final estL = _dominantFreqHz(out, channel: 0, sampleRate: sr);
        final estR = _dominantFreqHz(out, channel: 1, sampleRate: sr);
        expect((estL - freq).abs() / freq, lessThan(0.02));
        expect((estR - freq).abs() / freq, lessThan(0.02));
      });
    }

    test('two runs on identical input are bit-for-bit identical', () {
      final src = _sineStereo(
        frames: 24000,
        sampleRate: sr,
        freqL: 440.0,
        freqR: 660.0,
      );
      final run1 = wsolaTimeScaleStereoPcm(
        source: src,
        destFrames: 12000,
        sampleRate: sr,
      );
      final run2 = wsolaTimeScaleStereoPcm(
        source: src,
        destFrames: 12000,
        sampleRate: sr,
      );
      expect(run1.buffer.asUint32List(), equals(run2.buffer.asUint32List()));
    });

    test('L and R channels share identical frame offsets (stereo phase locked)', () {
      // R is strictly -0.5 * L at every source sample. Since WSOLA uses the same
      // offset tau_k and window for both channels, outR[i] == -0.5 * outL[i].
      const srcFrames = 16000;
      const destFrames = 8000;
      final src = Float32List(srcFrames * 2);
      for (var i = 0; i < srcFrames; i++) {
        final t = i / sr;
        final l = 0.6 * math.sin(2.0 * math.pi * 440.0 * t) +
            0.2 * math.cos(2.0 * math.pi * 880.0 * t);
        src[i * 2] = l;
        src[i * 2 + 1] = -0.5 * l;
      }

      final out = wsolaTimeScaleStereoPcm(
        source: src,
        destFrames: destFrames,
        sampleRate: sr,
      );
      for (var i = 0; i < destFrames; i++) {
        expect(out[i * 2 + 1], closeTo(-0.5 * out[i * 2], 1e-6));
      }
    });
  });

  group('T2: WSOLA boundary conditions & NaN sanitization', () {
    test('destFrames <= 0 returns empty; srcFrames == 0 returns all zeros', () {
      expect(
        wsolaTimeScaleStereoPcm(
          source: Float32List(200),
          destFrames: 0,
          sampleRate: 48000,
        ),
        isEmpty,
      );
      final zeros = wsolaTimeScaleStereoPcm(
        source: Float32List(0),
        destFrames: 100,
        sampleRate: 48000,
      );
      expect(zeros.length, 200);
      expect(zeros.every((v) => v == 0.0), isTrue);
    });

    test('NaN and Infinity in source are sanitized to finite output', () {
      final src = _sineStereo(
        frames: 4800,
        sampleRate: 48000,
        freqL: 440.0,
        freqR: 440.0,
      );
      src[0] = double.nan;
      src[1] = double.infinity;
      src[2000] = double.negativeInfinity;
      src[2001] = double.nan;
      final out = wsolaTimeScaleStereoPcm(
        source: src,
        destFrames: 2400,
        sampleRate: 48000,
      );
      expect(out.length, 4800);
      for (final v in out) {
        expect(v.isFinite, isTrue);
      }
    });

    test('short clip (< 20 ms) falls back to linear interpolation without out-of-bounds', () {
      // At 48 kHz, N = 960; use 300 -> 150 and 150 -> 300.
      final srcShort = _sineStereo(
        frames: 300,
        sampleRate: 48000,
        freqL: 440.0,
        freqR: 220.0,
      );
      final outShorter = wsolaTimeScaleStereoPcm(
        source: srcShort,
        destFrames: 150,
        sampleRate: 48000,
      );
      expect(outShorter.length, 300);
      expect(outShorter.every((v) => v.isFinite), isTrue);

      final outLonger = wsolaTimeScaleStereoPcm(
        source: srcShort,
        destFrames: 1200,
        sampleRate: 48000,
      );
      expect(outLonger.length, 2400);
      expect(outLonger.every((v) => v.isFinite), isTrue);
    });
  });
}
