import 'package:studio_chain_implication_probe/studio_chain_implication_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_chain_implication_probe with a real admission fixture.
void main() {
  test('L0607 ChainImplicationAdmission constructs', () {
    final a = ChainImplicationAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ChainImplicationAdmission runtime type name', () {
    expect(ChainImplicationAdmission().runtimeType.toString(), contains('Admission'));
  });
}
