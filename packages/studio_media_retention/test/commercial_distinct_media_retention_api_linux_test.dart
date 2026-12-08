import 'package:studio_media_retention/studio_media_retention.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_media_retention with a real admission fixture.
void main() {
  test('L0607 MediaRetentionAdmission constructs', () {
    final a = MediaRetentionAdmission();
    expect(a, isNotNull);
  });

  test('L0607 MediaRetentionAdmission runtime type name', () {
    expect(MediaRetentionAdmission().runtimeType.toString(), contains('Admission'));
  });
}
