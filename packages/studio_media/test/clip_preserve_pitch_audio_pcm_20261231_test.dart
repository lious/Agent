import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

Float32List _sinePcm(int frames, {int sampleRate = 48000}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final t = i / sampleRate;
    out[i * 2] = 0.5 * math.sin(2.0 * math.pi * 440.0 * t);
    out[i * 2 + 1] = -0.3 * math.sin(2.0 * math.pi * 440.0 * t);
  }
  return out;
}

void main() {
  group('T2: audio_pipeline preservePitch bypass, freeze, reverse, NaN & short clip', () {
    test('bypass when pecPreservePitch != true or rate == 1 && decodeN == destN is bit-identical to baseline', () {
      const frames = 2400;
      final src = _sinePcm(frames);
      final noFlag = mapProgramAudioSegmentStereoPcm(
        source: Float32List.fromList(src),
        decodeFrames: frames,
        destFrames: frames,
        segment: {
          'rate': Q.of(1).toJson(),
        },
      );
      final rate1Bypass = mapProgramAudioSegmentStereoPcm(
        source: Float32List.fromList(src),
        decodeFrames: frames,
        destFrames: frames,
        segment: {
          'rate': Q.of(1).toJson(),
          'pecPreservePitch': true,
        },
      );
      expect(rate1Bypass.buffer.asUint32List(), equals(noFlag.buffer.asUint32List()));
      expect(rate1Bypass.buffer.asUint32List(), equals(src.buffer.asUint32List()));
    });

    test('freeze + preservePitch outputs exact 0.0 even with NaN source', () {
      final src = _sinePcm(4800);
      src[0] = double.nan;
      src[10] = double.infinity;
      final out = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'rate': Q.of(2).toJson(),
          'pecPreservePitch': true,
          'pecAudioRetime': 'silence',
        },
      );
      expect(out.length, 4800);
      for (final s in out) {
        expect(s.isNaN, isFalse);
        expect(s, 0.0);
      }
    });

    test('reverse + preservePitch equals frame-reverse of forward preservePitch (L/R not swapped)', () {
      const decodeN = 4800;
      const destN = 2400;
      final src = _sinePcm(decodeN);
      final fwd = mapProgramAudioSegmentStereoPcm(
        source: Float32List.fromList(src),
        decodeFrames: decodeN,
        destFrames: destN,
        segment: {
          'rate': Q.of(2).toJson(),
          'pecPreservePitch': true,
        },
      );
      final rev = mapProgramAudioSegmentStereoPcm(
        source: Float32List.fromList(src),
        decodeFrames: decodeN,
        destFrames: destN,
        segment: {
          'rate': Q.of(2).toJson(),
          'pecPreservePitch': true,
          'pecAudioRetime': 'reverse',
        },
      );
      final expectedWsola = wsolaTimeScaleStereoPcm(
        source: src,
        destFrames: destN,
        sampleRate: 48000,
      );
      expect(fwd.buffer.asUint32List(), equals(expectedWsola.buffer.asUint32List()));
      for (var i = 0; i < destN; i++) {
        final mirror = destN - 1 - i;
        expect(rev[i * 2], fwd[mirror * 2]);
        expect(rev[i * 2 + 1], fwd[mirror * 2 + 1]);
      }
    });

    test('short clip fallback & NaN sanitization produce exact finite output', () {
      final src = _sinePcm(300);
      src[4] = double.nan;
      final out = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 300,
        destFrames: 150,
        segment: {
          'rate': Q.of(2).toJson(),
          'pecPreservePitch': true,
        },
      );
      expect(out.length, 300);
      expect(out.every((v) => v.isFinite), isTrue);
    });
  });

  group('T7: audio_pipeline fail-closed invalid pecPreservePitch & speedCurve/piecewise refusal', () {
    test('non-bool pecPreservePitch throws CLIP_RETIME_INVALID', () {
      expect(
        () => mapProgramAudioSegmentStereoPcm(
          source: _sinePcm(4800),
          decodeFrames: 4800,
          destFrames: 2400,
          segment: {
            'rate': Q.of(2).toJson(),
            'pecPreservePitch': 'yes',
          },
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
        ),
      );
    });

    test('T3: speedCurvePoints + preservePitch succeeds and matches constant-rate WSOLA / passthrough on constant curves', () {
      final src = _sinePcm(4800);
      final curvePts = [
        {'u': Q.of(0).toJson(), 'rate': Q.of(1).toJson()},
        {'u': Q.of(2400, 48000).toJson(), 'rate': Q.of(2).toJson()},
      ];
      final curve = SpeedCurveMap.fromPoints([
        for (final p in curvePts) SpeedCurvePoint.fromJson(p),
      ]);
      final expected = wsolaTimeScalePiecewiseStereoPcm(
        source: src,
        destFrames: 2400,
        sampleRate: 48000,
        segments: [
          for (final s in curve.toFrameSegments(
            srcFrames: 4800,
            destFrames: 2400,
            sampleRate: 48000,
          ))
            WsolaPiecewiseSegment(
              srcStartFrame: s.srcStartFrame,
              srcEndFrame: s.srcEndFrame,
              destStartFrame: s.destStartFrame,
              destEndFrame: s.destEndFrame,
            ),
        ],
      );
      final actual = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'speedCurvePoints': curvePts,
          'pecPreservePitch': true,
        },
      );
      expect(actual, equals(expected));

      // Constant-rate 2x curve (2-point and 3-point) matches constant-rate WSOLA sample-for-sample.
      final const2Expected = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'rate': Q.of(2).toJson(),
          'pecPreservePitch': true,
        },
      );
      for (final pts in [
        [
          {'u': Q.of(0).toJson(), 'rate': Q.of(2).toJson()},
          {'u': Q.of(2400, 48000).toJson(), 'rate': Q.of(2).toJson()},
        ],
        [
          {'u': Q.of(0).toJson(), 'rate': Q.of(2).toJson()},
          {'u': Q.of(1200, 48000).toJson(), 'rate': Q.of(2).toJson()},
          {'u': Q.of(2400, 48000).toJson(), 'rate': Q.of(2).toJson()},
        ],
      ]) {
        final out = mapProgramAudioSegmentStereoPcm(
          source: src,
          decodeFrames: 4800,
          destFrames: 2400,
          segment: {
            'speedCurvePoints': pts,
            'pecPreservePitch': true,
          },
        );
        expect(out, equals(const2Expected));
      }

      // Constant-rate 1x equal-length curve passes through sample-for-sample.
      final passthrough = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 4800,
        segment: {
          'speedCurvePoints': [
            {'u': Q.of(0).toJson(), 'rate': Q.of(1).toJson()},
            {'u': Q.of(4800, 48000).toJson(), 'rate': Q.of(1).toJson()},
          ],
          'pecPreservePitch': true,
        },
      );
      expect(passthrough, equals(src));
    });

    test('piecewise timeMap + preservePitch matches wsolaTimeScalePiecewiseStereoPcm, plus reverse & silence & speedCurve coexistence refusal', () {
      final src = _sinePcm(4800);
      final timeMap = {
        'kind': 'piecewise',
        'knots': [
          {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
          {'u': Q.of(1200, 48000).toJson(), 'v': Q.of(1800, 48000).toJson()},
          {'u': Q.of(2400, 48000).toJson(), 'v': Q.of(4800, 48000).toJson()},
        ],
      };
      final retime = RetimeMap.fromClipTimeMap({
        'timeMap': timeMap,
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(2400, 48000).toJson(),
        },
      });
      final expected = wsolaTimeScalePiecewiseStereoPcm(
        source: src,
        destFrames: 2400,
        sampleRate: 48000,
        segments: [
          for (final s in retime.toFrameSegments(
            srcFrames: 4800,
            destFrames: 2400,
            sampleRate: 48000,
          ))
            WsolaPiecewiseSegment(
              srcStartFrame: s.srcStartFrame,
              srcEndFrame: s.srcEndFrame,
              destStartFrame: s.destStartFrame,
              destEndFrame: s.destEndFrame,
            ),
        ],
      );

      final actual = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'timeMap': timeMap,
          'pecPreservePitch': true,
        },
      );
      expect(actual, equals(expected));

      // + reverse: exact stereo frame-pair reversal without L/R swap
      final reversed = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'timeMap': timeMap,
          'pecPreservePitch': true,
          'pecAudioRetime': 'reverse',
        },
      );
      expect(reversed.length, 4800);
      for (var i = 0; i < 2400; i++) {
        final mirror = 2400 - 1 - i;
        expect(reversed[i * 2], equals(expected[mirror * 2]));
        expect(reversed[i * 2 + 1], equals(expected[mirror * 2 + 1]));
      }

      // + silence (freeze): fresh zero-filled buffer, no NaN propagation
      final nanSrc = Float32List.fromList(src)..[0] = double.nan;
      final silenced = mapProgramAudioSegmentStereoPcm(
        source: nanSrc,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'timeMap': timeMap,
          'pecPreservePitch': true,
          'pecAudioRetime': 'silence',
        },
      );
      expect(silenced.length, 4800);
      expect(silenced.every((v) => v == 0.0 && v.isFinite), isTrue);

      // T4: speedCurvePoints takes precedence over piecewise timeMap, plus reverse & silence orthogonality
      final curvePts = [
        {'u': Q.of(0).toJson(), 'rate': Q.of(1).toJson()},
        {'u': Q.of(2400, 48000).toJson(), 'rate': Q.of(2).toJson()},
      ];
      final curveOnly = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'speedCurvePoints': curvePts,
          'pecPreservePitch': true,
        },
      );
      final coexist = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'timeMap': timeMap,
          'speedCurvePoints': curvePts,
          'pecPreservePitch': true,
        },
      );
      expect(coexist, equals(curveOnly));

      final curveReversed = mapProgramAudioSegmentStereoPcm(
        source: src,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'speedCurvePoints': curvePts,
          'pecPreservePitch': true,
          'pecAudioRetime': 'reverse',
        },
      );
      expect(curveReversed.length, 4800);
      for (var i = 0; i < 2400; i++) {
        final mirror = 2400 - 1 - i;
        expect(curveReversed[i * 2], equals(curveOnly[mirror * 2]));
        expect(curveReversed[i * 2 + 1], equals(curveOnly[mirror * 2 + 1]));
      }

      final curveSilenced = mapProgramAudioSegmentStereoPcm(
        source: nanSrc,
        decodeFrames: 4800,
        destFrames: 2400,
        segment: {
          'speedCurvePoints': curvePts,
          'pecPreservePitch': true,
          'pecAudioRetime': 'silence',
        },
      );
      expect(curveSilenced.length, 4800);
      expect(curveSilenced.every((v) => v == 0.0 && v.isFinite), isTrue);
    });

    test('T8: objective 440 Hz pitch preservation across bullet-time, ease-in-accel & slow 0.25->0.3->0.25 vs varispeed control', () {
      const sr = 48000;
      const durSec = 4;
      const destFrames = durSec * sr;
      final dur = Q.of(durSec);

      double dominantFreqHz(Float32List stereo, int startFrame, int windowFrames) {
        // Coarse-to-fine DFT peak search on left channel over [80, 1000] Hz.
        double magAt(double freq) {
          var re = 0.0;
          var im = 0.0;
          final w = 2.0 * math.pi * freq / sr;
          for (var i = 0; i < windowFrames; i++) {
            final hann = 0.5 * (1.0 - math.cos(2.0 * math.pi * i / (windowFrames - 1)));
            final x = stereo[(startFrame + i) * 2] * hann;
            re += x * math.cos(w * i);
            im -= x * math.sin(w * i);
          }
          return re * re + im * im;
        }

        var bestFreq = 440.0;
        var bestMag = -1.0;
        for (var f = 80.0; f <= 1000.0; f += 5.0) {
          final m = magAt(f);
          if (m > bestMag) {
            bestMag = m;
            bestFreq = f;
          }
        }
        var refinedFreq = bestFreq;
        var refinedMag = bestMag;
        for (var f = bestFreq - 5.0; f <= bestFreq + 5.0; f += 0.5) {
          final m = magAt(f);
          if (m > refinedMag) {
            refinedMag = m;
            refinedFreq = f;
          }
        }
        return refinedFreq;
      }

      final curves = <String, List<(Q uNorm, Q rate)>>{
        'bullet-time': [
          (Q.of(0), Q.of(1)),
          (Q.of(1, 4), Q.of(1)),
          (Q.of(1, 3), Q.of(1, 4)),
          (Q.of(2, 3), Q.of(1, 4)),
          (Q.of(3, 4), Q.of(1)),
          (Q.of(1), Q.of(1)),
        ],
        'ease-in-accel': [
          (Q.of(0), Q.of(1, 4)),
          (Q.of(1, 2), Q.of(1)),
          (Q.of(1), Q.of(2)),
        ],
        'slow-0.25-0.3-0.25': [
          (Q.of(0), Q.of(1, 4)),
          (Q.of(1, 2), Q.of(3, 10)),
          (Q.of(1), Q.of(1, 4)),
        ],
      };

      for (final entry in curves.entries) {
        final pts = [
          for (final p in entry.value) SpeedCurvePoint(p.$1 * dur, p.$2),
        ];
        final curve = SpeedCurveMap.fromPoints(pts);
        final srcFrames = sampleIndex(
          curve.sourceDuration,
          sr,
          Rounding.tiesToEven,
        ).toInt();
        final src = _sinePcm(srcFrames, sampleRate: sr);
        final ptsJson = [for (final p in pts) p.toJson()];

        final preserved = mapProgramAudioSegmentStereoPcm(
          source: src,
          decodeFrames: srcFrames,
          destFrames: destFrames,
          sampleRate: sr,
          segment: {
            'speedCurvePoints': ptsJson,
            'pecPreservePitch': true,
          },
        );
        final varispeed = mapProgramAudioSegmentStereoPcm(
          source: src,
          decodeFrames: srcFrames,
          destFrames: destFrames,
          sampleRate: sr,
          segment: {
            'speedCurvePoints': ptsJson,
            'pecPreservePitch': false,
          },
        );

        // Check representative windows across the 4s output (including slow regions).
        for (final frac in const [0.15, 0.45, 0.55, 0.85]) {
          final start = (destFrames * frac).round();
          final fPreserved = dominantFreqHz(preserved, start, 4096);
          expect(
            fPreserved,
            inInclusiveRange(440.0 * 0.97, 440.0 * 1.03),
            reason: '${entry.key} preservePitch at frac=$frac got $fPreserved Hz',
          );
        }

        // Control: in the slow region (0.50 for bullet-time/slow, 0.10 for ease-in),
        // varispeed shifts pitch far away from 440 Hz.
        final ctrlFrac = entry.key == 'ease-in-accel' ? 0.10 : 0.45;
        final fControl = dominantFreqHz(
          varispeed,
          (destFrames * ctrlFrac).round(),
          4096,
        );
        expect(
          (fControl - 440.0).abs(),
          greaterThan(100.0),
          reason: '${entry.key} varispeed control should shift pitch, got $fControl Hz',
        );
      }
    });
  });
}
