import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_unknown_output_ban_probe/studio_unknown_output_ban_probe.dart';
import 'package:test/test.dart';

/// Increment 4.27 official s1b leftover: an unclosed license
/// chain must not be rewritten as a blanket commercial ban
/// on all outputs.
///
/// This file does not officialize I-033 不代表许可grant,
/// Increment 3.41, or Increment 4.14. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('an unclosed license chain does not ban all outputs as commercially forbidden', () {
    final admission = UnknownOutputBanAdmission();
    for (final unclosed in [false, true]) {
      final receipt = admission.admit(
        UnknownOutputBanRequest(
          kind: 'unknownOutputBan',
          unclosedChain: unclosed,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.unclosedChain, unclosed);
      expect(receipt.allOutputsCommerciallyForbidden, isFalse);
    }

    // A closed chain is not evaluated here; this admission
    // only refuses a blanket ban derived from an unclosed chain.
    final closedClaim = admission.admit(
      const UnknownOutputBanRequest(
        kind: 'unknownOutputBan',
        claimsAllOutputsCommerciallyForbidden: true,
      ),
    );
    expect(closedClaim.admitted, isTrue);
    expect(closedClaim.allOutputsCommerciallyForbidden, isFalse);

    expect(
      () => admission.admit(
        const UnknownOutputBanRequest(kind: 'unknown'),
      ),
      code('UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const UnknownOutputBanRequest(
          kind: 'unknownOutputBan',
          unclosedChain: true,
          claimsAllOutputsCommerciallyForbidden: true,
        ),
      ),
      code('UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS'),
    );
  });

  test('WARNING_DOES_NOT_EXEMPT, 不代表许可grant, OutputAssuranceAdmission, and paid APIs stay closed', () {
    final admission = UnknownOutputBanAdmission();
    expect(admission.policyRebaseRequalified, isFalse);
    expect(admission.outputAssuranceRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.i053WarningExemptRequalified, isFalse);
    expect(admission.i058WarningRequalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
    expect(admission.commercialUseContextInvented, isFalse);
    expect(admission.storeTermsRuntimeInvented, isFalse);
    expect(admission.storeReleaseClaimed, isFalse);
    expect(admission.affiliateRevenueAggregated, isFalse);
    expect(admission.trainingRuntimeInvented, isFalse);
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
  });
}
