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

  group('T2: wsolaTimeScalePiecewiseStereoPcm', () {
    test('preserves 440Hz fundamental across 2-segment (0.5x->2.0x) and 3-segment (0.75x->1.0x->1.5x) at 48kHz & 44.1kHz', () {
      for (final sr in [48000, 44100]) {
        // 2-segment: 0.5x (0.4s dest from 0.2s src) -> 2.0x (0.4s dest from 0.8s src)
        final src2 = _sineStereo(frames: sr, sampleRate: sr, freqL: 440.0, freqR: 440.0);
        final dest2 = (sr * 0.8).round();
        final midDest2 = (sr * 0.4).round();
        final midSrc2 = (sr * 0.2).round();
        final out2 = wsolaTimeScalePiecewiseStereoPcm(
          source: src2,
          destFrames: dest2,
          sampleRate: sr,
          segments: [
            WsolaPiecewiseSegment(
              srcStartFrame: 0,
              srcEndFrame: midSrc2,
              destStartFrame: 0,
              destEndFrame: midDest2,
            ),
            WsolaPiecewiseSegment(
              srcStartFrame: midSrc2,
              srcEndFrame: sr,
              destStartFrame: midDest2,
              destEndFrame: dest2,
            ),
          ],
        );
        expect(out2.length, dest2 * 2);
        // Check steady interior of seg 0 and seg 1
        final seg0Slice = Float32List.sublistView(out2, (sr * 0.05).round() * 2, (sr * 0.35).round() * 2);
        final seg1Slice = Float32List.sublistView(out2, (sr * 0.45).round() * 2, (sr * 0.75).round() * 2);
        final f0 = _dominantFreqHz(seg0Slice, sampleRate: sr, channel: 0);
        final f1 = _dominantFreqHz(seg1Slice, sampleRate: sr, channel: 0);
        expect((f0 - 440.0).abs(), lessThanOrEqualTo(15.0));
        expect((f1 - 440.0).abs(), lessThanOrEqualTo(15.0));

        // 3-segment: 0.75x -> 1.0x -> 1.5x
        final sA = (sr * 0.3).round();
        final sB = (sr * 0.7).round();
        final sC = (sr * 1.3).round();
        final dA = (sr * 0.4).round();
        final dB = (sr * 0.8).round();
        final dC = (sr * 1.2).round();
        final src3 = _sineStereo(frames: sC, sampleRate: sr, freqL: 440.0, freqR: 440.0);
        final out3 = wsolaTimeScalePiecewiseStereoPcm(
          source: src3,
          destFrames: dC,
          sampleRate: sr,
          segments: [
            WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: sA, destStartFrame: 0, destEndFrame: dA),
            WsolaPiecewiseSegment(srcStartFrame: sA, srcEndFrame: sB, destStartFrame: dA, destEndFrame: dB),
            WsolaPiecewiseSegment(srcStartFrame: sB, srcEndFrame: sC, destStartFrame: dB, destEndFrame: dC),
          ],
        );
        expect(out3.length, dC * 2);
        for (final range in [
          ((sr * 0.05).round(), (sr * 0.35).round()),
          ((sr * 0.45).round(), (sr * 0.75).round()),
          ((sr * 0.85).round(), (sr * 1.15).round()),
        ]) {
          final sl = Float32List.sublistView(out3, range.$1 * 2, range.$2 * 2);
          final f = _dominantFreqHz(sl, sampleRate: sr, channel: 0);
          expect((f - 440.0).abs(), lessThanOrEqualTo(15.0));
        }
      }
    });

    test('5ms raised-cosine crossfade reduces boundary click vs hard splice and avoids DC amplitude dip', () {
      const sr = 48000;
      const frames = 24000;
      // Constant DC +0.5 on left, -0.5 on right across 2 1x segments: complementary weights w_out + w_in == 1.0 guarantee zero amplitude dip
      final dcSrc = Float32List(frames * 2);
      for (var i = 0; i < frames; i++) {
        dcSrc[i * 2] = 0.5;
        dcSrc[i * 2 + 1] = -0.5;
      }
      final dcOut = wsolaTimeScalePiecewiseStereoPcm(
        source: dcSrc,
        destFrames: 24000,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 12000, destStartFrame: 0, destEndFrame: 12000),
          WsolaPiecewiseSegment(srcStartFrame: 12000, srcEndFrame: 24000, destStartFrame: 12000, destEndFrame: 24000),
        ],
      );
      for (var i = 11700; i < 12300; i++) {
        expect(dcOut[i * 2], closeTo(0.5, 1e-5));
        expect(dcOut[i * 2 + 1], closeTo(-0.5, 1e-5));
      }

      // Continuous 440Hz sine across 0.5x -> 2.0x: hard splice has phase-jump click at boundary 12000,
      // while default 5ms raised-cosine crossfade smooths the boundary jump.
      final sineSrc = _sineStereo(frames: frames, sampleRate: sr, freqL: 440.0, freqR: 440.0, ampL: 0.8, ampR: 0.8);
      const segs = [
        WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 6000, destStartFrame: 0, destEndFrame: 12000),
        WsolaPiecewiseSegment(srcStartFrame: 6000, srcEndFrame: 24000, destStartFrame: 12000, destEndFrame: 24000),
      ];
      final smooth = wsolaTimeScalePiecewiseStereoPcm(
        source: sineSrc,
        destFrames: 24000,
        sampleRate: sr,
        segments: segs,
      );
      final hard = wsolaTimeScalePiecewiseStereoPcm(
        source: sineSrc,
        destFrames: 24000,
        sampleRate: sr,
        segments: segs,
        crossfadeFrames: 0,
      );
      double maxJump(Float32List buf) {
        var m = 0.0;
        for (var i = 11850; i < 12150; i++) {
          final d = (buf[i * 2] - buf[(i - 1) * 2]).abs();
          if (d > m) m = d;
        }
        return m;
      }
      // 440Hz amp 0.8 max natural per-sample delta is 0.8 * 2*pi*440/48000 ≈ 0.046
      expect(maxJump(smooth), lessThan(maxJump(hard)));
      expect(maxJump(smooth), lessThan(0.10));
    });

    test('all-1x piecewise is identity, full-source single segment matches wsolaTimeScaleStereoPcm, and filtered zero-dest single active segment slices strictly', () {
      const sr = 48000;
      final src = _sineStereo(frames: 4800, sampleRate: sr, freqL: 440.0, freqR: 330.0);

      // All-1x piecewise identity
      final idOut = wsolaTimeScalePiecewiseStereoPcm(
        source: src,
        destFrames: 4800,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 2400, destStartFrame: 0, destEndFrame: 2400),
          WsolaPiecewiseSegment(srcStartFrame: 2400, srcEndFrame: 4800, destStartFrame: 2400, destEndFrame: 4800),
        ],
      );
      for (var i = 0; i < src.length; i++) {
        expect(idOut[i], closeTo(src[i], 1e-6));
      }

      // Full-source single segment byte-identical to wsolaTimeScaleStereoPcm
      final singleRef = wsolaTimeScaleStereoPcm(source: src, destFrames: 2400, sampleRate: sr);
      final singlePw = wsolaTimeScalePiecewiseStereoPcm(
        source: src,
        destFrames: 2400,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 4800, destStartFrame: 0, destEndFrame: 2400),
        ],
      );
      expect(singlePw, equals(singleRef));

      // Filtered zero-dest leading segment (destLen == 0, srcLen == 800) -> single active segment
      // Case A: 1x passthrough must strictly slice [800, 4800), never mixing [0, 800)
      final tagged = Float32List(4800 * 2);
      for (var i = 0; i < 800; i++) {
        tagged[i * 2] = 0.99; // skipped prefix
        tagged[i * 2 + 1] = -0.99;
      }
      for (var i = 800; i < 4800; i++) {
        tagged[i * 2] = 0.25;
        tagged[i * 2 + 1] = -0.25;
      }
      final filtered1x = wsolaTimeScalePiecewiseStereoPcm(
        source: tagged,
        destFrames: 4000,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 800, destStartFrame: 0, destEndFrame: 0),
          WsolaPiecewiseSegment(srcStartFrame: 800, srcEndFrame: 4800, destStartFrame: 0, destEndFrame: 4000),
        ],
      );
      expect(filtered1x.length, 4000 * 2);
      for (var i = 0; i < 4000; i++) {
        expect(filtered1x[i * 2], closeTo(0.25, 1e-6));
        expect(filtered1x[i * 2 + 1], closeTo(-0.25, 1e-6));
      }

      // Case B: non-1x WSOLA delegation must strictly slice [800, 4800)
      final subOnly = Float32List.sublistView(tagged, 800 * 2, 4800 * 2);
      final expectedSubWsola = wsolaTimeScaleStereoPcm(
        source: subOnly,
        destFrames: 2000,
        sampleRate: sr,
      );
      final filteredWsola = wsolaTimeScalePiecewiseStereoPcm(
        source: tagged,
        destFrames: 2000,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 800, destStartFrame: 0, destEndFrame: 0),
          WsolaPiecewiseSegment(srcStartFrame: 800, srcEndFrame: 4800, destStartFrame: 0, destEndFrame: 2000),
        ],
      );
      expect(filteredWsola, equals(expectedSubWsola));
      for (var i = 0; i < 2000; i++) {
        expect(filteredWsola[i * 2], closeTo(0.25, 1e-4));
      }
    });

    test('short segments (<20ms), NaN/Inf sanitization, extreme rates (0.25x/4.0x) and invalid segments', () {
      const sr = 48000;
      final src = _sineStereo(frames: 4800, sampleRate: sr, freqL: 440.0, freqR: 220.0);
      src[0] = double.nan;
      src[1] = double.infinity;
      src[1000] = double.negativeInfinity;

      // Short segments (<20ms) + extreme rates
      final outShort = wsolaTimeScalePiecewiseStereoPcm(
        source: src,
        destFrames: 2400,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 100, destStartFrame: 0, destEndFrame: 400), // 0.25x, <20ms
          WsolaPiecewiseSegment(srcStartFrame: 100, srcEndFrame: 4800, destStartFrame: 400, destEndFrame: 2400),
        ],
      );
      expect(outShort.length, 4800);
      expect(outShort.every((v) => v.isFinite), isTrue);

      final outExtreme = wsolaTimeScalePiecewiseStereoPcm(
        source: src,
        destFrames: 4800,
        sampleRate: sr,
        segments: const [
          WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 4000, destStartFrame: 0, destEndFrame: 1000), // 4.0x
          WsolaPiecewiseSegment(srcStartFrame: 4000, srcEndFrame: 4800, destStartFrame: 1000, destEndFrame: 4800), // ~0.21x
        ],
      );
      expect(outExtreme.length, 9600);
      expect(outExtreme.every((v) => v.isFinite), isTrue);

      // Non-contiguous segments throw ArgumentError
      expect(
        () => wsolaTimeScalePiecewiseStereoPcm(
          source: src,
          destFrames: 2400,
          sampleRate: sr,
          segments: const [
            WsolaPiecewiseSegment(srcStartFrame: 0, srcEndFrame: 2400, destStartFrame: 0, destEndFrame: 1000),
            WsolaPiecewiseSegment(srcStartFrame: 2400, srcEndFrame: 4800, destStartFrame: 1200, destEndFrame: 2400),
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}
