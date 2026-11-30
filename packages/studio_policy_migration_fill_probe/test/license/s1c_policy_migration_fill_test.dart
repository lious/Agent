import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_policy_migration_fill_probe/studio_policy_migration_fill_probe.dart';
import 'package:test/test.dart';

/// Increment 4.42 official s1c leftover: when
/// an old policy record is missing during
/// migration, allow_with_warning must be
/// filled explicitly.
///
/// This file does not officialize the risk-
/// product labeling leftover, Increment 4.29's
/// wrap of “不因缺许可资料退回block”, or
/// Increment 4.26. InversePatch kind stays
/// restoreSnapshot. Project user_version stays
/// 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a missing old policy record must be explicitly filled with allow_with_warning on migration', () {
    final admission = PolicyMigrationFillAdmission();

    final kept = admission.admit(
      const PolicyMigrationFillRequest(kind: 'policyMigrationExplicitFill'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.missingOldPolicyLeftImplicit, isFalse);

    expect(
      () => admission.admit(
        const PolicyMigrationFillRequest(kind: 'unknown'),
      ),
      code('POLICY_MIGRATION_FILL_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PolicyMigrationFillRequest(
          kind: 'policyMigrationExplicitFill',
          leavesMissingOldPolicyImplicit: true,
        ),
      ),
      code('MISSING_POLICY_RECORD_MUST_BE_EXPLICITLY_FILLED'),
    );
  });

  test('risk-product wrap, 1C no-block, PolicyRebaseReceipt, C.5 typography, and FoundationApp stay closed', () {
    final admission = PolicyMigrationFillAdmission();
    expect(admission.operationFactDecisionRequalified, isFalse);
    expect(admission.auditEventSeparationRequalified, isFalse);
    expect(admission.consentRevocationRequalified, isFalse);
    expect(admission.personalOutputRightRequalified, isFalse);
    expect(admission.lamaTemporalRequalified, isFalse);
    expect(admission.policyRebaseRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.i058StoreReleaseRequalified, isFalse);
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
    expect(admission.schemaMigratorInvented, isFalse);
  });
}
