import 'package:studio_legacy_context_adapter_probe/studio_legacy_context_adapter_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_legacy_context_adapter_probe with a real admission fixture.
void main() {
  test('L0607 LegacyContextAdapterAdmission constructs', () {
    final a = LegacyContextAdapterAdmission();
    expect(a, isNotNull);
  });

  test('L0607 LegacyContextAdapterAdmission runtime type name', () {
    expect(LegacyContextAdapterAdmission().runtimeType.toString(), contains('Admission'));
  });
}
