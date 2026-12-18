import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('describeAnimatedAssWarnings (pure Dart)', () {
    test('returns empty list for empty warning set', () {
      expect(describeAnimatedAssWarnings(const <String>{}), isEmpty);
    });

    test('maps every animated ASS warning code to Chinese summary while preserving raw code', () {
      final warnings = <String>{
        'ASS_FONT_SUBSTITUTED:Missing->Noto',
        'ASS_FONT_COVERAGE_SUBSTITUTED:Latin->CJK',
        'ASS_LAYOUT_MAY_CHANGE',
        'captionMotionDurationScaled',
        '${kAssMotionDegradedPrefix}c1:bounceIn',
        'captionMotionOrphanCaption:ghost-1',
        'CUSTOM_UNKNOWN_CODE',
      };
      final lines = describeAnimatedAssWarnings(warnings);
      expect(lines.length, warnings.length);
      for (final code in warnings) {
        expect(lines.any((l) => l.contains(code)), isTrue, reason: 'missing $code');
      }
      expect(
        lines.any((l) => l.contains('字幕 c1 的动效 bounceIn 无法在 ASS 边车无损表达')),
        isTrue,
      );
      expect(
        lines.any((l) => l.contains('字体回退替换（Missing->Noto）')),
        isTrue,
      );
      expect(
        lines.any((l) => l.contains('字形覆盖不足已替换为回退字体（Latin->CJK）')),
        isTrue,
      );
      expect(
        lines.any((l) => l.contains('入场/退场动效总时长超过字幕时长')),
        isTrue,
      );
      expect(
        lines.any((l) => l.contains('发现未匹配字幕的动效配置：ghost-1')),
        isTrue,
      );
    });
  });
}
