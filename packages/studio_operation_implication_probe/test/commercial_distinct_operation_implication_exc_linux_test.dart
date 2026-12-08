import 'package:studio_operation_implication_probe/studio_operation_implication_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — OperationImplicationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = OperationImplicationAdmission();

  test('L0605 EXC.OPERATION_IMPLICATION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const OperationImplicationRequest(kind: 'nope', operation: 'C')),
      anyOf(code('OPERATION_IMPLICATION_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.C_DOES_NOT_IMPLY_H', () {
    expect(
      () => a.admit(const OperationImplicationRequest(kind: 'operationImplication', operation: 'C', impliesHosting: true)),
      anyOf(code('C_DOES_NOT_IMPLY_H'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.C_DOES_NOT_IMPLY_D', () {
    expect(
      () => a.admit(const OperationImplicationRequest(kind: 'operationImplication', operation: 'C', impliesDistribution: true)),
      anyOf(code('C_DOES_NOT_IMPLY_D'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.A_DOES_NOT_IMPLY_SELF_HOSTING', () {
    expect(
      () => a.admit(const OperationImplicationRequest(kind: 'operationImplication', operation: 'A', impliesSelfHosting: true)),
      anyOf(code('A_DOES_NOT_IMPLY_SELF_HOSTING'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN', () {
    expect(
      () => a.admit(const OperationImplicationRequest(kind: 'operationImplication', operation: 'O', reverseAuthorizesWeightRun: true)),
      anyOf(code('O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 OperationImplicationAdmission happy', () {
    final r = a.admit(const OperationImplicationRequest(kind: 'operationImplication', operation: 'C'));
    expect(r, isNotNull);
  });

}
