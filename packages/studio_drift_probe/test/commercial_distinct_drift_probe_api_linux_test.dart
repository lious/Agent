import 'package:studio_drift_probe/studio_drift_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_drift_probe with a real admission fixture.
void main() {
  test('L0607 RecordingDriftAdmission constructs', () {
    final a = RecordingDriftAdmission();
    expect(a, isNotNull);
  });

  test('L0607 RecordingDriftAdmission runtime type name', () {
    expect(RecordingDriftAdmission().runtimeType.toString(), contains('Admission'));
  });
}
