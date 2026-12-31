import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  group('Group B #1 (PEC) / D3 ClipRetimeSpec (T1-T4)', () {
    test(
      'T1: extractClipRetimeByClipId collects only pecReverse/pecFreeze, ignores legacy reverse/freeze, deep-copies input',
      () {
        final nestedPayload = <String, dynamic>{'unexpected': [1, 2]};
        final rawClips = <String, dynamic>{
          'clip-legacy-only': {'reverse': true, 'freeze': true},
          'clip-false': {'pecReverse': false, 'pecFreeze': false},
          'clip-rev': {'pecReverse': true, 'reverse': false, 'lift': 1.0},
          'clip-frz': {'pecFreeze': true, 'freeze': false},
          'clip-invalid': {'pecReverse': nestedPayload},
          'clip-filtered-out': {'pecReverse': true},
        };

        final extracted = extractClipRetimeByClipId(
          rawClips,
          clipIds: const {
            'clip-legacy-only',
            'clip-false',
            'clip-rev',
            'clip-frz',
            'clip-invalid',
          },
        );

        expect(extracted, isNotNull);
        expect(
          extracted!.keys.toSet(),
          equals({'clip-rev', 'clip-frz', 'clip-invalid'}),
        );
        expect(extracted['clip-rev'], equals({'pecReverse': true}));
        expect(extracted['clip-frz'], equals({'pecFreeze': true}));
        expect(extracted['clip-invalid']!['pecReverse'], equals(nestedPayload));

        // Mutating original input must not mutate extracted deep copy
        (nestedPayload['unexpected'] as List).add(99);
        expect(
          ((extracted['clip-invalid']!['pecReverse'] as Map)['unexpected']
              as List),
          equals([1, 2]),
        );

        // Returns null when no clip qualifies
        expect(
          extractClipRetimeByClipId({
            'clip-a': {'reverse': true, 'freeze': true},
            'clip-b': {'pecReverse': false, 'pecFreeze': false},
          }),
          isNull,
        );
        expect(extractClipRetimeByClipId(null), isNull);
        expect(extractClipRetimeByClipId(const <String, dynamic>{}), isNull);
      },
    );

    test(
      'T2: ClipRetimeSpec parses missing/false/true, rejects non-bool with CLIP_RETIME_INVALID, reports isIdentity accurately',
      () {
        final missing = ClipRetimeSpec.fromProfessionalClipConfig(null);
        expect(missing.reverse, isFalse);
        expect(missing.freeze, isFalse);
        expect(missing.isIdentity, isTrue);

        final empty = ClipRetimeSpec.fromProfessionalClipConfig(
          const <String, dynamic>{'reverse': true, 'freeze': true},
        );
        expect(empty.isIdentity, isTrue);

        final falseFlags = ClipRetimeSpec.fromProfessionalClipConfig(
          const {'pecReverse': false, 'pecFreeze': false},
        );
        expect(falseFlags.isIdentity, isTrue);

        final rev = ClipRetimeSpec.fromProfessionalClipConfig(
          const {'pecReverse': true},
        );
        expect(rev.reverse, isTrue);
        expect(rev.freeze, isFalse);
        expect(rev.isIdentity, isFalse);

        final frz = ClipRetimeSpec.fromProfessionalClipConfig(
          const {'pecFreeze': true},
        );
        expect(frz.reverse, isFalse);
        expect(frz.freeze, isTrue);
        expect(frz.isIdentity, isFalse);

        final both = parseClipRetimeSpec(
          const {'pecReverse': true, 'pecFreeze': true},
        );
        expect(both.reverse, isTrue);
        expect(both.freeze, isTrue);
        expect(both.isIdentity, isFalse);

        for (final bad in <Object?>[
          'not-a-map',
          {'pecReverse': 'true'},
          {'pecReverse': 1},
          {'pecReverse': null},
          {'pecFreeze': 'yes'},
          {'pecFreeze': 0},
          {'pecFreeze': null},
        ]) {
          expect(
            () => ClipRetimeSpec.fromProfessionalClipConfig(bad),
            throwsA(
              isA<ClipRetimeException>().having(
                (e) => e.code,
                'code',
                clipRetimeInvalidCode,
              ),
            ),
          );
        }
      },
    );

    test(
      'T3: reverse formula maps first frame -> last frame and last frame -> first frame across linear rate=2, speedCurve, and piecewise-linear',
      () {
        const spec = ClipRetimeSpec(reverse: true);
        expect(
          spec.remapFrameIndex(0, firstFrameIndex: 0, lastFrameIndex: 9),
          9,
        );
        expect(
          spec.remapFrameIndex(9, firstFrameIndex: 0, lastFrameIndex: 9),
          0,
        );
        expect(
          spec.remapFrameIndex(3, firstFrameIndex: 0, lastFrameIndex: 9),
          6,
        );

        double fRate2(double u) => 1.5 + 2.0 * u;
        const tFirst = 2.0;
        const tLast = 2.9;
        expect(
          fRate2(spec.remapTimelineSeconds(tFirst, tFirst: tFirst, tLast: tLast) - tFirst),
          closeTo(fRate2(tLast - tFirst), 1e-9),
        );
        expect(
          fRate2(spec.remapTimelineSeconds(tLast, tFirst: tFirst, tLast: tLast) - tFirst),
          closeTo(fRate2(0.0), 1e-9),
        );

        double fCurve(double u) => u * u;
        const tMid = 2.3;
        final mirrored = spec.remapTimelineSeconds(tMid, tFirst: tFirst, tLast: tLast);
        expect(mirrored, closeTo(2.6, 1e-9));
        expect(fCurve(mirrored - tFirst), closeTo(fCurve(0.6), 1e-9));
      },
    );

    test(
      'T4: freeze holds first frame across entire clip, wins over reverse when both are true, and does not reverse keyframe local time',
      () {
        const freezeOnly = ClipRetimeSpec(freeze: true);
        const both = ClipRetimeSpec(reverse: true, freeze: true);

        for (var i = 0; i < 10; i++) {
          expect(
            freezeOnly.remapFrameIndex(i, firstFrameIndex: 0, lastFrameIndex: 9),
            0,
          );
          expect(
            both.remapFrameIndex(i, firstFrameIndex: 0, lastFrameIndex: 9),
            0,
          );
          final tq = 1.0 + i * 0.1;
          expect(
            freezeOnly.remapTimelineSeconds(tq, tFirst: 1.0, tLast: 1.9),
            closeTo(1.0, 1e-9),
          );
          expect(
            both.remapTimelineSeconds(tq, tFirst: 1.0, tLast: 1.9),
            closeTo(1.0, 1e-9),
          );
        }

        final opacityTrack = KeyframeTrack(
          property: 'opacity',
          schema: AnimatedPropertySchema.registered('opacity'),
          keys: [
            BezierKeyframe(time: 0.0, value: 0.2),
            BezierKeyframe(time: 1.0, value: 0.9),
          ],
        );
        const evaluator = KeyframeEvaluator();
        expect(evaluator.evaluate(opacityTrack, 0.0), closeTo(0.2, 1e-6));
        expect(evaluator.evaluate(opacityTrack, 0.9), closeTo(0.83, 1e-6));
      },
    );
  });
}
