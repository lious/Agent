import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// G9 iris / circle wipe transition progress, Euclidean circle geometry, and
/// closed parameter validation (plan 2026-12-18).
void main() {
  Matcher throwsUnsupported() => throwsA(
    isA<StudioException>().having(
      (e) => e.code,
      'code',
      'UNSUPPORTED_EDIT_TECHNIQUE',
    ),
  );

  group('irisWipeTransitionProgress', () {
    test('endpoints, midpoint, and out-of-bounds clamping are exact', () {
      final cut = Q.of(1);
      final before = Q.of(1, 5);
      final after = Q.of(1, 5);
      expect(
        irisWipeTransitionProgress(cut - before - Q.of(1, 10), cut, before, after),
        Q.of(0),
      );
      expect(
        irisWipeTransitionProgress(cut - before, cut, before, after),
        Q.of(0),
      );
      expect(
        irisWipeTransitionProgress(cut, cut, before, after),
        Q.of(1, 2),
      );
      expect(
        irisWipeTransitionProgress(cut + after, cut, before, after),
        Q.of(1),
      );
      expect(
        irisWipeTransitionProgress(cut + after + Q.of(1, 10), cut, before, after),
        Q.of(1),
      );
    });

    test('non-integer NTSC frame rate 30000/1001 stays exact rational', () {
      final fps = FrameRate(30000, 1001);
      final cut = fps.frameTime(BigInt.from(30));
      final before = fps.frameTime(BigInt.from(6));
      final after = fps.frameTime(BigInt.from(6));
      expect(
        irisWipeTransitionProgress(cut - before, cut, before, after),
        Q.of(0),
      );
      expect(
        irisWipeTransitionProgress(cut, cut, before, after),
        Q.of(1, 2),
      );
      expect(
        irisWipeTransitionProgress(cut + after, cut, before, after),
        Q.of(1),
      );
    });
  });

  group('irisWipeSelectsIncoming', () {
    test('open vs close at midpoint p=0.5: center vs all 4 corners invert', () {
      const w = 128;
      const h = 72;
      final cx = w ~/ 2;
      final cy = h ~/ 2;
      final corners = [
        (0, 0),
        (w - 1, 0),
        (0, h - 1),
        (w - 1, h - 1),
      ];
      // mode='open': center selects B (true), all 4 corners select A (false).
      expect(irisWipeSelectsIncoming(cx, cy, w, h, 0.5, 'open'), isTrue);
      for (final (x, y) in corners) {
        expect(irisWipeSelectsIncoming(x, y, w, h, 0.5, 'open'), isFalse);
      }
      // mode='close': center selects A (false), all 4 corners select B (true).
      expect(irisWipeSelectsIncoming(cx, cy, w, h, 0.5, 'close'), isFalse);
      for (final (x, y) in corners) {
        expect(irisWipeSelectsIncoming(x, y, w, h, 0.5, 'close'), isTrue);
      }
    });

    test('four-quadrant mirror symmetry holds for both even and odd canvas sizes', () {
      for (final (w, h) in [(128, 72), (17, 13)]) {
        for (final mode in ['open', 'close']) {
          for (final p in [0.25, 0.5, 0.75]) {
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                final v = irisWipeSelectsIncoming(x, y, w, h, p, mode);
                expect(irisWipeSelectsIncoming(w - 1 - x, y, w, h, p, mode), v);
                expect(irisWipeSelectsIncoming(x, h - 1 - y, w, h, p, mode), v);
                expect(
                  irisWipeSelectsIncoming(w - 1 - x, h - 1 - y, w, h, p, mode),
                  v,
                );
              }
            }
          }
        }
      }
    });

    test('endpoints p<=0 and p>=1 select A and B respectively', () {
      for (final mode in ['open', 'close']) {
        expect(irisWipeSelectsIncoming(64, 36, 128, 72, 0.0, mode), isFalse);
        expect(irisWipeSelectsIncoming(0, 0, 128, 72, 0.0, mode), isFalse);
        expect(irisWipeSelectsIncoming(64, 36, 128, 72, 1.0, mode), isTrue);
        expect(irisWipeSelectsIncoming(0, 0, 128, 72, 1.0, mode), isTrue);
      }
    });

    test('out-of-range p or illegal mode refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
      expect(
        () => irisWipeSelectsIncoming(0, 0, 16, 16, -0.01, 'open'),
        throwsUnsupported(),
      );
      expect(
        () => irisWipeSelectsIncoming(0, 0, 16, 16, 1.01, 'open'),
        throwsUnsupported(),
      );
      expect(
        () => irisWipeSelectsIncoming(0, 0, 16, 16, double.nan, 'open'),
        throwsUnsupported(),
      );
      expect(
        () => irisWipeSelectsIncoming(0, 0, 16, 16, 0.5, 'expand'),
        throwsUnsupported(),
      );
    });
  });

  group('requireClosedIrisWipeParameters & mode', () {
    Map<String, dynamic> validParams({Object? mode}) => {
      'sequenceId': 'seq-1',
      'trackId': 'track-1',
      'leftClipId': 'clip-a',
      'rightClipId': 'clip-b',
      'cut': Q.of(1).toJson(),
      'before': Q.of(1, 5).toJson(),
      'after': Q.of(1, 5).toJson(),
      'mode': mode ?? irisWipeTransitionDefaultMode,
    };

    test('accepts open and close modes', () {
      expect(
        () => requireClosedIrisWipeParameters(validParams(mode: 'open')),
        returnsNormally,
      );
      expect(
        () => requireClosedIrisWipeParameters(validParams(mode: 'close')),
        returnsNormally,
      );
    });

    test('refuses illegal mode values', () {
      for (final bad in [
        'in',
        'out',
        'circle',
        'iris',
        'OPEN',
        '',
        1,
        true,
        null,
        const ['open'],
      ]) {
        final p = validParams()..['mode'] = bad;
        expect(
          () => requireClosedIrisWipeParameters(p),
          throwsUnsupported(),
          reason: 'Expected refusal for mode=$bad',
        );
      }
    });

    test('refuses unapproved extension keys, missing keys, and empty ids', () {
      for (final extra in [
        'centerX',
        'centerY',
        'feather',
        'softness',
        'aspect',
        'shape',
        'invert',
        'direction',
        'colorRgb',
        'easing',
      ]) {
        final p = validParams();
        p[extra] = 0.5;
        expect(
          () => requireClosedIrisWipeParameters(p),
          throwsUnsupported(),
          reason: 'Expected refusal for extra key $extra',
        );
      }
      final missing = validParams()..remove('mode');
      expect(
        () => requireClosedIrisWipeParameters(missing),
        throwsUnsupported(),
      );
      final emptyId = validParams()..['leftClipId'] = '';
      expect(
        () => requireClosedIrisWipeParameters(emptyId),
        throwsUnsupported(),
      );
    });

    test('IrisWipeTransitionSample.toRecipe emits p and mode', () {
      final sample = IrisWipeTransitionSample(
        progress: Q.of(1, 2),
        mode: 'close',
      );
      expect(sample.toRecipe(), {
        'p': Q.of(1, 2).toJson(),
        'mode': 'close',
      });
    });
  });
}
