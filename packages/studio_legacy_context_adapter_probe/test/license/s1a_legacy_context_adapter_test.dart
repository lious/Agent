import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_legacy_context_adapter_probe/studio_legacy_context_adapter_probe.dart';
import 'package:test/test.dart';

/// Increment 4.43 official s1a leftover: the
/// old 8D context is only an adapter layer
/// and must not allow alone.
///
/// This file does not officialize the
/// unverified API-terms leftover, Increment
/// 3.35 trusted-role bounds, or a
/// CommercialUseContext evaluator.
/// InversePatch kind stays restoreSnapshot.
/// Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('the old 8D context is only an adapter layer and must not allow alone', () {
    final admission = LegacyContextAdapterAdmission();

    final kept = admission.admit(
      const LegacyContextAdapterRequest(kind: 'legacyContextAdapterOnly'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.legacyEightDContextAllowedAlone, isFalse);

    expect(
      () => admission.admit(
        const LegacyContextAdapterRequest(kind: 'unknown'),
      ),
      code('LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LegacyContextAdapterRequest(
          kind: 'legacyContextAdapterOnly',
          treatsLegacyEightDContextAsStandaloneAllow: true,
        ),
      ),
      code('LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE'),
    );
  });

  test('unverified-terms wrap, 3.35 trusted-role, CommercialUseContext, C.5 typography, and FoundationApp stay closed', () {
    final admission = LegacyContextAdapterAdmission();
    expect(admission.policyMigrationFillRequalified, isFalse);
    expect(admission.operationFactDecisionRequalified, isFalse);
    expect(admission.auditEventSeparationRequalified, isFalse);
    expect(admission.consentRevocationRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.roleTrustedConfigRequalified, isFalse);
    expect(admission.personalExemptionRequalified, isFalse);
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
    expect(admission.schemaMigratorInvented, isFalse);
  });
}
