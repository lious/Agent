import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// G2 push even-pixel displacement (plan 2026-12-17).
/// Must match C++ round_half_even for half values.
void main() {
  group('roundHalfEven', () {
    test('half values go to even', () {
      expect(roundHalfEven(0.5), 0);
      expect(roundHalfEven(1.5), 2);
      expect(roundHalfEven(2.5), 2);
      expect(roundHalfEven(3.5), 4);
      expect(roundHalfEven(4.5), 4);
    });
    test('non-half rounds nearest', () {
      expect(roundHalfEven(1.4), 1);
      expect(roundHalfEven(1.6), 2);
      expect(roundHalfEven(0.0), 0);
      expect(roundHalfEven(2.0), 2);
    });
  });

  group('pushEvenDisplacement', () {
    test('endpoints and even mid for W=128', () {
      expect(pushEvenDisplacement(p: 0, extent: 128), 0);
      expect(pushEvenDisplacement(p: 1, extent: 128), 128);
      final mid = pushEvenDisplacement(p: 0.5, extent: 128);
      expect(mid.isEven, isTrue);
      expect(mid, 64); // 2 * roundHalfEven(0.5*128/2)=2*roundHalfEven(32)=64
    });
    test('p=0.25 W=64 → even', () {
      // 2 * roundHalfEven(0.25*64/2)=2*roundHalfEven(8)=16
      expect(pushEvenDisplacement(p: 0.25, extent: 64), 16);
    });
    test('odd extent refuses', () {
      expect(
        () => pushEvenDisplacement(p: 0.5, extent: 63),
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
}
