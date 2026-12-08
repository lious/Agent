import 'package:studio_caption_safe_area_probe/studio_caption_safe_area_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — CaptionSafeAreaAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = CaptionSafeAreaAdmission();

  test('L0604 EXC.SAFE_AREA_INVALID bad length', () {
    expect(
      () => a.admit(const CaptionSafeAreaRequest(
        safeAreaInsets: [0.1, 0.1],
        layoutNormalized: [0.2, 0.2, 0.8, 0.8],
      )),
      code('SAFE_AREA_INVALID'),
    );
  });

  test('L0604 EXC.LAYOUT_RECT_INVALID inverted box', () {
    expect(
      () => a.admit(const CaptionSafeAreaRequest(
        safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
        layoutNormalized: [0.8, 0.8, 0.2, 0.2],
      )),
      code('LAYOUT_RECT_INVALID'),
    );
  });

  test('L0604 EXC.SAFE_AREA_VIOLATION outside insets', () {
    expect(
      () => a.admit(const CaptionSafeAreaRequest(
        safeAreaInsets: [0.2, 0.2, 0.2, 0.2],
        layoutNormalized: [0.05, 0.05, 0.5, 0.5],
      )),
      code('SAFE_AREA_VIOLATION'),
    );
  });

  test('L0604 CaptionSafeAreaAdmission happy inside', () {
    final r = a.admit(const CaptionSafeAreaRequest(
      safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
      layoutNormalized: [0.2, 0.2, 0.8, 0.8],
    ));
    expect(r.stayedInsideSafeArea, isTrue);
  });
}
