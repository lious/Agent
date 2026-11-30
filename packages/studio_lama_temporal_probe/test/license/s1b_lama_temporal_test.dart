import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_lama_temporal_probe/studio_lama_temporal_probe.dart';
import 'package:test/test.dart';

/// Increment 4.37 official s1b leftover: per-frame
/// LaMa must not be passed off as already-
/// implemented temporal inpainting.
///
/// This file does not officialize the V2/V3
/// commitment leftover, Increment 4.35, or
/// I-058 FIXTURES_UNQUALIFIED. InversePatch kind
/// stays restoreSnapshot. Project user_version
/// stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('per-frame LaMa must not be passed off as already-implemented temporal inpainting', () {
    final admission = LamaTemporalAdmission();

    final kept = admission.admit(
      const LamaTemporalRequest(kind: 'lamaTemporalIsolation'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.frameLamaIsTemporalInpainting, isFalse);

    expect(
      () => admission.admit(
        const LamaTemporalRequest(kind: 'unknown'),
      ),
      code('LAMA_TEMPORAL_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LamaTemporalRequest(
          kind: 'lamaTemporalIsolation',
          treatsFrameLamaAsTemporalInpainting: true,
        ),
      ),
      code('FRAME_LAMA_NOT_TEMPORAL_INPAINTING'),
    );
  });

  test('V2/V3 wrap, variant-capability interchange, I-058 fixtures, C.5 typography, and FoundationApp stay closed', () {
    final admission = LamaTemporalAdmission();
    expect(admission.weightLicenseScopeRequalified, isFalse);
    expect(admission.variantCapabilityRequalified, isFalse);
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.apiLicenseScopeRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.i058FixturesRequalified, isFalse);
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
