import 'package:studio_operation_fact_decision_probe/studio_operation_fact_decision_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_operation_fact_decision_probe with a real admission fixture.
void main() {
  test('L0607 OperationFactDecisionAdmission constructs', () {
    final a = OperationFactDecisionAdmission();
    expect(a, isNotNull);
  });

  test('L0607 OperationFactDecisionAdmission runtime type name', () {
    expect(OperationFactDecisionAdmission().runtimeType.toString(), contains('Admission'));
  });
}
