import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// G8 dip-to-color transition progress, two-phase weights, and closed parameter
/// validation (plan 2026-12-18).
void main() {
  Matcher throwsUnsupported() => throwsA(
    isA<StudioException>().having(
      (e) => e.code,
      'code',
      'UNSUPPORTED_EDIT_TECHNIQUE',
    ),
  );

  group('dipToColorTransitionProgress', () {
    test('endpoints and midpoint match luma/push/slide/wipe formula', () {
      final cut = Q.of(1);
      final before = Q.of(1, 5);
      final after = Q.of(1, 5);
      expect(
        dipToColorTransitionProgress(cut - before, cut, before, after),
        Q.of(0),
      );
      expect(
        dipToColorTransitionProgress(cut + after, cut, before, after),
        Q.of(1),
      );
      expect(
        dipToColorTransitionProgress(cut, cut, before, after),
        Q.of(1, 2),
      );
    });
  });

  group('dipToColorPhaseWeights', () {
    test('p in {0, 0.25, 0.5, 0.75, 1} yields exact two-phase weights', () {
      final w0 = dipToColorPhaseWeights(0.0);
      expect(w0.phase, 1);
      expect(w0.leftWeight, 1.0);
      expect(w0.colorWeight, 0.0);
      expect(w0.rightWeight, 0.0);

      final w25 = dipToColorPhaseWeights(0.25);
      expect(w25.phase, 1);
      expect(w25.leftWeight, 0.5);
      expect(w25.colorWeight, 0.5);
      expect(w25.rightWeight, 0.0);

      final w50 = dipToColorPhaseWeights(0.5);
      expect(w50.phase, 1);
      expect(w50.leftWeight, 0.0);
      expect(w50.colorWeight, 1.0);
      expect(w50.rightWeight, 0.0);

      final w75 = dipToColorPhaseWeights(0.75);
      expect(w75.phase, 2);
      expect(w75.leftWeight, 0.0);
      expect(w75.colorWeight, 0.5);
      expect(w75.rightWeight, 0.5);

      final w100 = dipToColorPhaseWeights(1.0);
      expect(w100.phase, 2);
      expect(w100.leftWeight, 0.0);
      expect(w100.colorWeight, 0.0);
      expect(w100.rightWeight, 1.0);
    });

    test('out-of-range or non-finite p refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
      expect(() => dipToColorPhaseWeights(-0.01), throwsUnsupported());
      expect(() => dipToColorPhaseWeights(1.01), throwsUnsupported());
      expect(() => dipToColorPhaseWeights(double.nan), throwsUnsupported());
    });
  });

  group('requireClosedDipToColorParameters & colorRgb', () {
    Map<String, dynamic> validParams({Object? colorRgb}) => {
      'sequenceId': 'seq-1',
      'trackId': 'track-1',
      'leftClipId': 'clip-a',
      'rightClipId': 'clip-b',
      'cut': Q.of(1).toJson(),
      'before': Q.of(1, 5).toJson(),
      'after': Q.of(1, 5).toJson(),
      'colorRgb': colorRgb ?? dipToColorBlackRgb,
    };

    test('accepts black, white, and custom 0..255 int RGB', () {
      expect(
        () => requireClosedDipToColorParameters(
          validParams(colorRgb: dipToColorBlackRgb),
        ),
        returnsNormally,
      );
      expect(
        () => requireClosedDipToColorParameters(
          validParams(colorRgb: dipToColorWhiteRgb),
        ),
        returnsNormally,
      );
      expect(
        () => requireClosedDipToColorParameters(
          validParams(colorRgb: const [32, 128, 224]),
        ),
        returnsNormally,
      );
    });

    test('refuses illegal colorRgb (length, range, double, bool, string)', () {
      for (final bad in [
        [0, 0],
        [0, 0, 0, 255],
        [-1, 0, 0],
        [0, 256, 0],
        [0.0, 0, 0],
        [0, 128.5, 0],
        [true, 0, 0],
        ['0', 0, 0],
        'black',
        null,
      ]) {
        final p = validParams()..['colorRgb'] = bad;
        expect(
          () => requireClosedDipToColorParameters(p),
          throwsUnsupported(),
          reason: 'Expected refusal for colorRgb=$bad',
        );
      }
    });

    test('refuses unapproved extension keys and empty ids', () {
      for (final extra in [
        'direction',
        'softness',
        'feather',
        'easing',
        'midpoint',
        'holdFrames',
        'audioMix',
      ]) {
        final p = validParams();
        p[extra] = 1;
        expect(
          () => requireClosedDipToColorParameters(p),
          throwsUnsupported(),
          reason: 'Expected refusal for extra key $extra',
        );
      }
      final missing = validParams()..remove('colorRgb');
      expect(
        () => requireClosedDipToColorParameters(missing),
        throwsUnsupported(),
      );
      final emptyId = validParams()..['leftClipId'] = '';
      expect(
        () => requireClosedDipToColorParameters(emptyId),
        throwsUnsupported(),
      );
    });

    test('DipToColorTransitionSample.toRecipe emits p and colorRgb', () {
      final sample = DipToColorTransitionSample(
        progress: Q.of(1, 2),
        colorRgb: const [32, 128, 224],
      );
      expect(sample.toRecipe(), {
        'p': Q.of(1, 2).toJson(),
        'colorRgb': [32, 128, 224],
      });
    });
  });
}
