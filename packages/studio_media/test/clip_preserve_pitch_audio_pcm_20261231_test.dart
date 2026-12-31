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

    test('speedCurvePoints + preservePitch throws CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED', () {
      expect(
        () => mapProgramAudioSegmentStereoPcm(
          source: _sinePcm(4800),
          decodeFrames: 4800,
          destFrames: 2400,
          segment: {
            'speedCurvePoints': [
              {'t': Q.of(0).toJson(), 'rate': Q.of(1).toJson()},
              {'t': Q.of(2400, 48000).toJson(), 'rate': Q.of(2).toJson()},
            ],
            'pecPreservePitch': true,
          },
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED',
          ),
        ),
      );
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

      // speedCurvePoints + piecewise coexistence still throws CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED
      expect(
        () => mapProgramAudioSegmentStereoPcm(
          source: src,
          decodeFrames: 4800,
          destFrames: 2400,
          segment: {
            'timeMap': timeMap,
            'speedCurvePoints': [
              {'t': Q.of(0).toJson(), 'rate': Q.of(1).toJson()},
              {'t': Q.of(2400, 48000).toJson(), 'rate': Q.of(2).toJson()},
            ],
            'pecPreservePitch': true,
          },
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED',
          ),
        ),
      );
    });
  });
}
