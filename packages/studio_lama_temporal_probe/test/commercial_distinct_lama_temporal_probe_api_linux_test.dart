import 'package:studio_lama_temporal_probe/studio_lama_temporal_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_lama_temporal_probe with a real admission fixture.
void main() {
  test('L0607 LamaTemporalAdmission constructs', () {
    final a = LamaTemporalAdmission();
    expect(a, isNotNull);
  });

  test('L0607 LamaTemporalAdmission runtime type name', () {
    expect(LamaTemporalAdmission().runtimeType.toString(), contains('Admission'));
  });
}
