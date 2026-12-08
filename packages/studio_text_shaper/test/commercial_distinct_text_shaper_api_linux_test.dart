import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

void main() {
  TextStyleParams style({double fontSizePx = 24}) => TextStyleParams(
        fontSizePx: fontSizePx,
        fillRGBA: const [1, 1, 1, 1],
        strokePx: 1,
        shadow: const TextShadow(
          offsetX: 1,
          offsetY: 1,
          blurPx: 2,
          rgba: [0, 0, 0, 0.5],
        ),
        lineHeight: 1.2,
        letterSpacing: 0,
        alignment: TextAlignment.center,
        layoutRect: const [10, 10, 200, 80],
      );

  test('L0607 TextStyleParams validates font size bounds', () {
    expect(() => style(fontSizePx: 2).validate(), throwsA(isA<StudioException>()));
  });

  test('L0607 TextStyleParams accepts normal style', () {
    final s = style();
    s.validate();
    expect(s.fontSizePx, 24);
  });

  test('L0607 TextShadow validates blur', () {
    expect(
      () => const TextShadow(offsetX: 0, offsetY: 0, blurPx: -1, rgba: [0, 0, 0, 1]).validate(),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 FillRule values are distinct', () {
    expect(FillRule.evenOdd, isNot(FillRule.nonZero));
  });

  test('L0607 TextAlignment values include justify', () {
    expect(TextAlignment.values, contains(TextAlignment.justify));
  });

  test('L0607 ColorFontForms tags empty by default', () {
    const f = ColorFontForms();
    expect(f.present, isFalse);
    expect(f.tags, isEmpty);
  });
}
