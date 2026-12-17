import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// G6 slide even-pixel displacement + progress (plan 2026-12-17).
/// Geometry differs from push: outgoing fixed, incoming covers.
void main() {
  group('slideTransitionProgress', () {
    test('endpoints match luma/push formula', () {
      final cut = Q.of(1);
      final before = Q.of(1, 5);
      final after = Q.of(1, 5);
      expect(slideTransitionProgress(cut - before, cut, before, after), Q.of(0));
      expect(slideTransitionProgress(cut + after, cut, before, after), Q.of(1));
      expect(
        slideTransitionProgress(cut, cut, before, after),
        Q.of(1, 2),
      );
    });
  });

  group('slideEvenDisplacement', () {
    test('endpoints and even mid for W=128', () {
      expect(slideEvenDisplacement(p: 0, extent: 128), 0);
      expect(slideEvenDisplacement(p: 1, extent: 128), 128);
      final mid = slideEvenDisplacement(p: 0.5, extent: 128);
      expect(mid.isEven, isTrue);
      expect(mid, 64);
    });
    test('p=0.25 W=64 → even', () {
      expect(slideEvenDisplacement(p: 0.25, extent: 64), 16);
    });
    test('odd extent refuses', () {
      expect(
        () => slideEvenDisplacement(p: 0.5, extent: 63),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );
    });
  });

  group('roundHalfEven shared with push', () {
    test('half values go to even', () {
      expect(roundHalfEven(0.5), 0);
      expect(roundHalfEven(1.5), 2);
      expect(roundHalfEven(2.5), 2);
    });
  });
}
