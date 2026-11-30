import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_operation_fact_decision_probe/studio_operation_fact_decision_probe.dart';
import 'package:test/test.dart';

/// Increment 4.41 official s1a leftover:
/// download, submit, release, archive, and
/// output operations must record both license
/// facts and the execution decision.
///
/// This file does not officialize the build-
/// integrity leftover, Increment 4.40, or the
/// Increment 4.27 wrap. InversePatch kind stays
/// restoreSnapshot. Project user_version stays
/// 9. I-013 job archival is not invented.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('download, submit, release, archive, and output must record facts and the execution decision', () {
    final admission = OperationFactDecisionAdmission();

    final kept = admission.admit(
      const OperationFactDecisionRequest(kind: 'operationFactDecisionRecording'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.factsOrDecisionOmitted, isFalse);

    expect(
      () => admission.admit(
        const OperationFactDecisionRequest(kind: 'unknown'),
      ),
      code('OPERATION_FACT_DECISION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const OperationFactDecisionRequest(
          kind: 'operationFactDecisionRecording',
          omitsFactsOrDecisionOnDownloadSubmitReleaseArchiveOrOutput: true,
        ),
      ),
      code('OPERATION_MUST_RECORD_FACTS_AND_DECISION'),
    );
  });

  test('build-integrity wrap, event-separation, warning-as-auth, C.5 typography, and FoundationApp stay closed', () {
    final admission = OperationFactDecisionAdmission();
    expect(admission.auditEventSeparationRequalified, isFalse);
    expect(admission.consentRevocationRequalified, isFalse);
    expect(admission.personalOutputRightRequalified, isFalse);
    expect(admission.lamaTemporalRequalified, isFalse);
    expect(admission.weightLicenseScopeRequalified, isFalse);
    expect(admission.variantCapabilityRequalified, isFalse);
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.workbenchChromeRequalified, isFalse);
    expect(admission.typographyC5Requalified, isFalse);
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
    expect(admission.typographyRuntimeInvented, isFalse);
    expect(admission.capabilityCatalogInvented, isFalse);
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
    expect(admission.schemaV10Merged, isFalse);
    expect(admission.editProposalsInvented, isFalse);
    expect(admission.foundationAppRewritten, isFalse);
    expect(admission.i010Requalified, isFalse);
    expect(admission.completeOpenTypeShapingClaimed, isFalse);
    expect(admission.losslessAssRoundTripClaimed, isFalse);
    expect(admission.bitIdenticalGpuClaimed, isFalse);
    expect(admission.secondAccountRuntimeInvented, isFalse);
    expect(admission.alternateEndpointInvented, isFalse);
    expect(admission.authBypassRuntimeInvented, isFalse);
  });
}
