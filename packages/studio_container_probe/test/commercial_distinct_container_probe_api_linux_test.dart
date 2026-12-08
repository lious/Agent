import 'package:studio_container_probe/studio_container_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_container_probe with a real admission fixture.
void main() {
  test('L0607 ContainerDemuxAdmission constructs', () {
    final a = ContainerDemuxAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ContainerDemuxAdmission runtime type name', () {
    expect(ContainerDemuxAdmission().runtimeType.toString(), contains('Admission'));
  });
}
