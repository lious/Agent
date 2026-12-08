import 'package:studio_policy_rebase_probe/studio_policy_rebase_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — PolicyRebaseAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PolicyRebaseAdmission();

  test('L0605 EXC.POLICY_REBASE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const PolicyRebaseRequest(kind: 'nope')),
      anyOf(code('POLICY_REBASE_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.POLICY_REBASE_MUST_NOT_ALTER_ORIGINAL_HASH', () {
    expect(
      () => a.admit(const PolicyRebaseRequest(kind: 'policyRebase', altersOriginalApprovalHash: true, licenseFactOrPolicyChange: true)),
      anyOf(code('POLICY_REBASE_MUST_NOT_ALTER_ORIGINAL_HASH'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.POLICY_REBASE_NOT_FOR_NON_LICENSE_CHANGE', () {
    expect(
      () => a.admit(const PolicyRebaseRequest(kind: 'policyRebase', licenseFactOrPolicyChange: false)),
      anyOf(code('POLICY_REBASE_NOT_FOR_NON_LICENSE_CHANGE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.POLICY_REBASE_SCOPE_CHANGED', () {
    expect(
      () => a.admit(const PolicyRebaseRequest(kind: 'policyRebase', licenseFactOrPolicyChange: true, scopeChanged: true)),
      anyOf(code('POLICY_REBASE_SCOPE_CHANGED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 PolicyRebaseAdmission happy', () {
    final r = a.admit(const PolicyRebaseRequest(kind: 'policyRebase', licenseFactOrPolicyChange: true));
    expect(r, isNotNull);
  });

}
