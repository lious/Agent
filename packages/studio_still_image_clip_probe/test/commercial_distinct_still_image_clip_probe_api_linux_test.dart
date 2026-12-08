import 'package:studio_still_image_clip_probe/studio_still_image_clip_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_still_image_clip_probe with a real admission fixture.
void main() {
  test('L0607 StillImageClipAdmission constructs', () {
    final a = StillImageClipAdmission();
    expect(a, isNotNull);
  });

  test('L0607 StillImageClipAdmission runtime type name', () {
    expect(StillImageClipAdmission().runtimeType.toString(), contains('Admission'));
  });
}
