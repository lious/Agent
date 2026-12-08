/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_text_shaper.TextStyleParams distinct product assert', () {
    final s=TextStyleParams(fontSizePx: 24, fillRGBA: const [1,1,1,1], strokePx: 0, shadow: const TextShadow(offsetX:0,offsetY:0,blurPx:0,rgba:[0,0,0,1]), lineHeight: 1.2, letterSpacing: 0, alignment: TextAlignment.left, layoutRect: const [0,0,10,10]);
    s.validate(); expect(s.fontSizePx, 24);
  });

}
