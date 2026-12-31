import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

void main() {
  group('T1: Reverse stereo frame order, L/R pairing, destN==1, rate=2 & speedCurve', () {
    test('reverses stereo frames in-pair without swapping L/R', () {
      const destN = 8;
      final src = Float32List(destN * 2);
      for (var i = 0; i < destN; i++) {
        src[i * 2] = (i + 1) * 0.1; // L > 0
        src[i * 2 + 1] = -(i + 1) * 0.05; // R < 0
      }

      final rev = applyPecAudioRetimeStereoPcm(
        src,
        destFrames: destN,
        mode: 'reverse',
      );
      expect(rev.length, destN * 2);
      for (var i = 0; i < destN; i++) {
        final mirror = destN - 1 - i;
        expect(rev[i * 2], src[mirror * 2]);
        expect(rev[i * 2 + 1], src[mirror * 2 + 1]);
        expect(rev[i * 2], greaterThan(0));
        expect(rev[i * 2 + 1], lessThan(0));
      }
    });

    test('destN == 1 is unchanged', () {
      final single = Float32List.fromList([0.25, -0.75]);
      final rev = applyPecAudioRetimeStereoPcm(
        single,
        destFrames: 1,
        mode: 'reverse',
      );
      expect(rev[0], closeTo(0.25, 1e-7));
      expect(rev[1], closeTo(-0.75, 1e-7));
    });

    test('rate = 2 and speedCurve mapped PCM reversed equals frame-reverse of forward mapped PCM', () {
      const srcFrames = 16;
      const destFrames = 8;
      final src = Float32List(srcFrames * 2);
      for (var i = 0; i < srcFrames; i++) {
        src[i * 2] = (i + 1) / 32.0;
        src[i * 2 + 1] = -(i + 1) / 64.0;
      }

      final forwardRate2 = mapConstantRateStereoPcm(
        source: src,
        destFrames: destFrames,
        rate: Q.of(2),
      );
      final reversedRate2 = applyPecAudioRetimeStereoPcm(
        forwardRate2,
        destFrames: destFrames,
        mode: 'reverse',
      );
      for (var i = 0; i < destFrames; i++) {
        final mirror = destFrames - 1 - i;
        expect(reversedRate2[i * 2], forwardRate2[mirror * 2]);
        expect(reversedRate2[i * 2 + 1], forwardRate2[mirror * 2 + 1]);
      }

      final curve = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(destFrames, 48000), Q.of(2)),
      ]);
      final forwardCurve = mapSpeedCurveStereoPcm(
        source: src,
        destFrames: destFrames,
        map: curve,
      );
      final reversedCurve = applyPecAudioRetimeStereoPcm(
        forwardCurve,
        destFrames: destFrames,
        mode: 'reverse',
      );
      for (var i = 0; i < destFrames; i++) {
        final mirror = destFrames - 1 - i;
        expect(reversedCurve[i * 2], forwardCurve[mirror * 2]);
        expect(reversedCurve[i * 2 + 1], forwardCurve[mirror * 2 + 1]);
      }
    });
  });

  group('T2: Freeze silence exact 0.0 (NaN-safe) & end-to-end prepareAudio', () {
    test('silence outputs exact 0.0 even when source contains NaN / Infinity', () {
      final dirty = Float32List.fromList([
        double.nan,
        double.infinity,
        double.negativeInfinity,
        0.9,
        -0.5,
        double.nan,
      ]);
      final out = applyPecAudioRetimeStereoPcm(
        dirty,
        destFrames: 3,
        mode: 'silence',
      );
      expect(out.length, 6);
      for (final s in out) {
        expect(s.isNaN, isFalse);
        expect(s, 0.0);
      }
    });

    test('unsupported pecAudioRetime mode fails closed with CLIP_RETIME_INVALID', () {
      expect(
        () => applyPecAudioRetimeStereoPcm(
          Float32List(4),
          destFrames: 2,
          mode: 'bogus',
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
        ),
      );
    });

    test('end-to-end mixProgramAudioSegmentsWithMixerToSink with applyPecAudioRetimeStereoPcm produces exact reversed and silent mix', () {
      const frames = 240;
      final src = Float32List(frames * 2);
      for (var i = 0; i < frames; i++) {
        src[i * 2] = 0.05 + (i / frames) * 0.4;
        src[i * 2 + 1] = -0.05 - (i / frames) * 0.2;
      }
      final graph = AudioBusGraph(
        [AudioBus(id: 'bus-master', inputs: const [])],
        'bus-master',
      );
      Float32List mixOne(String? mode) {
        final mapped = applyPecAudioRetimeStereoPcm(
          Float32List.fromList(src),
          destFrames: frames,
          mode: mode,
        );
        final out = Float32List(frames * 2);
        var offset = 0;
        mixProgramAudioSegmentsWithMixerToSink(
          graph: graph,
          segments: [
            {
              'destStart': 0,
              'sampleCount': frames,
              'trackId': 'A1',
              'busId': 'bus-master',
              'gainDb': 0.0,
              'pecAudioRetime': ?mode,
            },
          ],
          pcmByIndex: [mapped],
          sampleCount: frames,
          onBlock: (block) {
            out.setRange(offset, offset + block.length, block);
            offset += block.length;
          },
        );
        return out;
      }

      final fwd = mixOne(null);
      final rev = mixOne('reverse');
      final sil = mixOne('silence');
      for (var i = 0; i < frames; i++) {
        final mirror = frames - 1 - i;
        expect(rev[i * 2], fwd[mirror * 2]);
        expect(rev[i * 2 + 1], fwd[mirror * 2 + 1]);
        expect(sil[i * 2], 0.0);
        expect(sil[i * 2 + 1], 0.0);
      }
    });
  });
}
