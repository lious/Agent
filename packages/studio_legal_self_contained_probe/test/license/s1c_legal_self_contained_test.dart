import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_legal_self_contained_probe/studio_legal_self_contained_probe.dart';
import 'package:test/test.dart';

/// Increment 4.12 official 1C leftover: a package must not
/// be labeled “合法自包含.” Technical sourceCompleteness=
/// selfContained is not a legal claim.
///
/// This file does not re-qualify FONT_REDISTRIBUTION_FACT,
/// I-033 “不代表许可grant,” Increment 2.50 packMode /
/// sourceCompleteness, or Increment 3.41
/// OutputAssuranceAdmission. It does not officialize the
/// already-complete commercial-redistribution leftover.
/// InversePatch kind stays restoreSnapshot. Project
/// user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a package must not be labeled legally self-contained, even when sourceCompleteness is selfContained', () {
    final admission = LegalSelfContainedAdmission();
    for (final completeness in [
      'selfContained',
      'proxyOnly',
      'externalRefs',
      'incomplete',
    ]) {
      final receipt = admission.admit(
        LegalSelfContainedRequest(
          kind: 'legalSelfContainedLabel',
          sourceCompleteness: completeness,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.legallySelfContained, isFalse);
      expect(receipt.sourceCompleteness, completeness);
    }

    expect(
      () => admission.admit(
        const LegalSelfContainedRequest(
          kind: 'unknown',
          sourceCompleteness: 'selfContained',
        ),
      ),
      code('LEGAL_SELF_CONTAINED_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LegalSelfContainedRequest(
          kind: 'unknown',
          sourceCompleteness: 'selfContained',
          claimsLegallySelfContained: true,
        ),
      ),
      code('LEGAL_SELF_CONTAINED_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LegalSelfContainedRequest(
          kind: 'legalSelfContainedLabel',
          sourceCompleteness: 'selfContained',
          claimsLegallySelfContained: true,
        ),
      ),
      code('LEGAL_SELF_CONTAINED_FORBIDDEN'),
    );
    expect(
      () => admission.admit(
        const LegalSelfContainedRequest(
          kind: 'legalSelfContainedLabel',
          sourceCompleteness: 'incomplete',
          claimsLegallySelfContained: true,
        ),
      ),
      code('LEGAL_SELF_CONTAINED_FORBIDDEN'),
    );
  });

  test('FONT_REDISTRIBUTION_FACT, I-033 grant, sourceCompleteness, OutputAssuranceAdmission, and paid APIs stay closed', () {
    final admission = LegalSelfContainedAdmission();
    expect(admission.fontRedistributionRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.sourceCompletenessRequalified, isFalse);
    expect(admission.packModeRequalified, isFalse);
    expect(admission.outputAssuranceRequalified, isFalse);
    expect(admission.commercialRedistributionOfficialized, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
  });
}
