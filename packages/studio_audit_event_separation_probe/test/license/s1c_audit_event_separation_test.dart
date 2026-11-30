import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_audit_event_separation_probe/studio_audit_event_separation_probe.dart';
import 'package:test/test.dart';

/// Increment 4.40 official s1c leftover: fact
/// assessment, policy version, execution
/// decision, warnings, non-license gates, and
/// job/plan/revision must stay separate events.
///
/// This file does not officialize the third-
/// party conversion-package leftover, Increment
/// 3.22, or Increment 4.39. InversePatch kind
/// stays restoreSnapshot. Project user_version
/// stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('fact, policy, decision, warning, gate, and job events must remain separate', () {
    final admission = AuditEventSeparationAdmission();

    final kept = admission.admit(
      const AuditEventSeparationRequest(kind: 'auditEventSeparation'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.auditEventsCollapsed, isFalse);

    expect(
      () => admission.admit(
        const AuditEventSeparationRequest(kind: 'unknown'),
      ),
      code('AUDIT_EVENT_SEPARATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const AuditEventSeparationRequest(
          kind: 'auditEventSeparation',
          collapsesAuditEventKinds: true,
        ),
      ),
      code('AUDIT_EVENTS_MUST_REMAIN_SEPARATE'),
    );
  });

  test('conversion-package wrap, audit-journal metadata, consent-revocation, C.5 typography, and FoundationApp stay closed', () {
    final admission = AuditEventSeparationAdmission();
    expect(admission.consentRevocationRequalified, isFalse);
    expect(admission.personalOutputRightRequalified, isFalse);
    expect(admission.lamaTemporalRequalified, isFalse);
    expect(admission.weightLicenseScopeRequalified, isFalse);
    expect(admission.variantCapabilityRequalified, isFalse);
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.auditJournalRequalified, isFalse);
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
