import 'package:studio_policy_migration_fill_probe/studio_policy_migration_fill_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — PolicyMigrationFillAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PolicyMigrationFillAdmission();

  test('L0604 EXC.POLICY_MIGRATION_FILL_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const PolicyMigrationFillRequest(
        kind: 'nope',
      )),
      code('POLICY_MIGRATION_FILL_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.MISSING_POLICY_RECORD_MUST_BE_EXPLICITLY_FILLED', () {
    expect(
      () => a.admit(const PolicyMigrationFillRequest(
        kind: 'policyMigrationExplicitFill', leavesMissingOldPolicyImplicit: true,
      )),
      code('MISSING_POLICY_RECORD_MUST_BE_EXPLICITLY_FILLED'),
    );
  });

  test('L0604 PolicyMigrationFillAdmission happy', () {
    final r = a.admit(const PolicyMigrationFillRequest(
      kind: 'policyMigrationExplicitFill',
    ));
    expect(r, isNotNull);
  });

}
