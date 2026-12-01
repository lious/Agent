import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_release_compliance/studio_release_compliance.dart';
import 'package:test/test.dart';

void main() {
  test('consistent fixtures preflight but never claim a store review pass', () {
    final coordinator = ReleaseComplianceCoordinator();
    final report = coordinator.runPreflight();
    expect(report.consistent, isTrue);
    expect(report.codeLayerPreflightPassed, isTrue);
    expect(report.commercialRiskPresent, isTrue);
    expect(report.storeReviewPassed, isFalse);
    expect(report.liveStoreSubmitted, isFalse);
    expect(report.v022Claimed, isFalse);
    expect(coordinator.v022Claimed, isFalse);
    expect(coordinator.liveStoreSubmitted, isFalse);
    expect(coordinator.liveVendorConnected, isFalse);
    expect(coordinator.networkRequestCount, 0);
    expect(
      () => coordinator.markStoreReviewPassed(),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          commercialRiskBlocksStorePass,
        ),
      ),
    );
  });

  test('undeclared collection is PRIVACY_UNDECLARED_CAPABILITY', () {
    final checker = const PrivacyManifestChecker();
    final report = checker.check(
      manifest: ComplianceFixtures.consistentManifest(StoreKind.googlePlay),
      capabilities: [
        ...ComplianceFixtures.studioCapabilities(includeCommercialRisk: false),
        DeclaredRuntimeCapability(
          id: 'telemetry-location',
          kind: CapabilityKind.telemetry,
          collects: {CollectedDataCategory.location},
        ),
      ],
    );
    expect(report.consistent, isFalse);
    expect(
      report.findings.map((item) => item.code),
      contains(privacyUndeclaredCapability),
    );
    expect(
      report.findings.map((item) => item.path),
      contains('telemetry-location'),
    );
  });

  test('missing required-reason APIs are flagged', () {
    final manifest = StorePrivacyManifest(
      store: StoreKind.appleAppStore,
      declaredCapabilityIds: {'sdk-filesystem'},
      declaredCategories: const {},
    );
    final report = const PrivacyManifestChecker().check(
      manifest: manifest,
      capabilities: [
        DeclaredRuntimeCapability(
          id: 'sdk-filesystem',
          kind: CapabilityKind.sdk,
          collects: const {},
          requiredReasonApis: const {
            ComplianceFixtures.fileTimestampApi,
          },
        ),
      ],
    );
    expect(
      report.findings.single.code,
      privacyRequiredReasonMissing,
    );
  });

  test('export-encryption mismatch is flagged', () {
    final manifest = StorePrivacyManifest(
      store: StoreKind.googlePlay,
      declaredCapabilityIds: {'connector-cloud-ai'},
      declaredCategories: {CollectedDataCategory.userContent},
      declaresUserDataExport: true,
      declaresExportEncryption: false,
    );
    final report = const PrivacyManifestChecker().check(
      manifest: manifest,
      capabilities: [
        DeclaredRuntimeCapability(
          id: 'connector-cloud-ai',
          kind: CapabilityKind.connector,
          collects: {CollectedDataCategory.userContent},
          exportsUserData: true,
          exportEncrypted: true,
        ),
      ],
    );
    expect(report.findings.single.code, privacyExportEncryptionMismatch);
  });

  test('IAP and store entitlements must be declared', () {
    final manifest = StorePrivacyManifest(
      store: StoreKind.microsoftStore,
      declaredCapabilityIds: {'entitlement-iap'},
      declaredCategories: {CollectedDataCategory.purchaseHistory},
      declaresInAppPurchases: false,
      microsoftCapabilities: const {},
    );
    final report = const PrivacyManifestChecker().check(
      manifest: manifest,
      capabilities: [
        DeclaredRuntimeCapability(
          id: 'entitlement-iap',
          kind: CapabilityKind.storeEntitlement,
          collects: {CollectedDataCategory.purchaseHistory},
          requiresInAppPurchases: true,
          requiredStoreEntitlements: const {'internetClient'},
        ),
      ],
    );
    expect(
      report.findings.map((item) => item.code).toSet(),
      equals({storeEntitlementMismatch}),
    );
    expect(report.findings, hasLength(2));
  });

  test('unknown or allow_with_warning artifacts block a store pass', () {
    final checker = const PrivacyManifestChecker();
    for (final cap in [
      DeclaredRuntimeCapability(
        id: 'sdk-ffmpeg',
        kind: CapabilityKind.sdk,
        collects: const {},
        licenseStatus: 'unknown',
        licenseDisposition: 'allow_with_warning',
      ),
      DeclaredRuntimeCapability(
        id: 'model-pack-weights',
        kind: CapabilityKind.modelPack,
        collects: const {},
        licenseStatus: 'unknown',
      ),
    ]) {
      final report = checker.check(
        manifest: StorePrivacyManifest(
          store: StoreKind.appleAppStore,
          declaredCapabilityIds: {cap.id},
          declaredCategories: const {},
        ),
        capabilities: [cap],
      );
      expect(report.consistent, isTrue);
      expect(report.commercialRiskPresent, isTrue);
      expect(report.storeReviewPassed, isFalse);
      expect(
        () => checker.markStoreReviewPassed(report),
        throwsA(
          isA<StudioException>().having(
            (error) => error.code,
            'code',
            commercialRiskBlocksStorePass,
          ),
        ),
      );
    }
  });

  test('a clean preflight still cannot claim a live store review', () {
    final report = const PrivacyManifestChecker().check(
      manifest: ComplianceFixtures.consistentManifest(StoreKind.web),
      capabilities: ComplianceFixtures.studioCapabilities(
        includeCommercialRisk: false,
      ),
    );
    expect(report.consistent, isTrue);
    expect(report.commercialRiskPresent, isFalse);
    expect(report.storeReviewPassed, isFalse);
    expect(report.v022Claimed, isFalse);
    expect(
      () => const PrivacyManifestChecker().markStoreReviewPassed(report),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          storeComplianceUnverifiedInStore,
        ),
      ),
    );
  });

  test('crash reporter redacts PII, drops when opted out, and never networks', () {
    final reporter = InMemoryFakeCrashReporter(capacity: 3);
    expect(reporter.crashTelemetryOptIn, isFalse);
    reporter.recordCrash(
      'fatal Bearer abc.def token api_key=sk-live-123 '
      'user ada@example.com at /home/ada/project '
      r'or C:\Users\ada\file phone +1-555-123-4567',
    );
    expect(reporter.queued, isEmpty);
    expect(reporter.droppedWhenOptedOut, 1);

    final preview = reporter.previewRedaction(
      'Bearer abc.def api_key=sk-live-123 ada@example.com '
      r'/Users/ada/project C:\Users\ada\file (555) 123-4567',
    );
    expect(preview, contains('Bearer [REDACTED]'));
    expect(preview, contains('api_key=[REDACTED]'));
    expect(preview, contains('[REDACTED]'));
    expect(preview, isNot(contains('sk-live-123')));
    expect(preview, isNot(contains('ada@example.com')));
    expect(preview, isNot(contains('/Users/ada/')));
    expect(preview, isNot(contains(r'C:\Users\ada\')));
    expect(preview, isNot(contains('555) 123')));

    reporter.setOptIn(true);
    reporter.recordCrash(
      'crash Bearer tok-aaa for ada@example.com at /home/ada/x',
    );
    reporter.recordAnr('anr');
    reporter.addBreadcrumb('crumb');
    reporter.recordFatal('fatal');
    expect(reporter.queued, hasLength(3), reason: 'ring buffer capacity 3');
    expect(
      reporter.queued.map((item) => item.kind).toList(),
      [
        CrashEventKind.anr,
        CrashEventKind.breadcrumb,
        CrashEventKind.fatalError,
      ],
    );
    expect(reporter.networkRequestCount, 0);
    expect(reporter.liveVendorConnected, isFalse);
    reporter.flush();
    expect(reporter.networkRequestCount, 0);

    // The evicted crash message should have been redacted while it lived;
    // record a new crash and inspect it.
    reporter.recordCrash(
      'crash Bearer tok-aaa for ada@example.com at /home/ada/x',
    );
    final crash = reporter.queued.last;
    expect(crash.message, contains('Bearer [REDACTED]'));
    expect(crash.message, isNot(contains('tok-aaa')));
    expect(crash.message, isNot(contains('ada@example.com')));
    expect(crash.message, isNot(contains('/home/ada/')));

    reporter.setOptIn(false);
    expect(reporter.queued, isEmpty);
    reporter.recordFatal('late');
    expect(reporter.queued, isEmpty);
  });

  test('region matrix governs telemetry, cloud AI, rights, and store flags', () {
    final catalog = const RegionPolicyCatalog();
    for (final policy in RegionPolicyCatalog.all) {
      expect(policy.telemetryDefaultOptIn, isFalse);
      expect(policy.storeDistributionReady, isFalse);
      expect(policy.rightToDelete, isTrue);
      expect(policy.rightToExportData, isTrue);
    }
    expect(catalog.policyFor(ComplianceRegion.cn).storeRestricted, isTrue);
    expect(catalog.policyFor(ComplianceRegion.cn).cloudAiAvailable, isFalse);
    expect(catalog.policyFor(ComplianceRegion.eu).cloudAiAvailable, isTrue);
    expect(catalog.policyFor(ComplianceRegion.uk).cloudAiAvailable, isTrue);
    expect(catalog.policyFor(ComplianceRegion.jp).cloudAiAvailable, isTrue);

    final coordinator = ReleaseComplianceCoordinator(
      region: ComplianceRegion.cn,
    );
    expect(
      () => coordinator.assertCloudAiAllowed(),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          regionCloudAiUnavailable,
        ),
      ),
    );
    expect(
      () => coordinator.claimStoreDistributionReady(),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          regionStoreRestricted,
        ),
      ),
    );

    coordinator.region = ComplianceRegion.eu;
    coordinator.assertCloudAiAllowed();
    expect(
      () => coordinator.claimStoreDistributionReady(),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          storeComplianceUnverifiedInStore,
        ),
      ),
    );
    final exported = coordinator.requestExport();
    final deleted = coordinator.requestDeletion();
    expect(exported.status, 'recorded-locally-not-submitted-to-vendor');
    expect(deleted.status, 'recorded-locally-not-submitted-to-vendor');
    expect(exported.kind, 'export');
    expect(deleted.kind, 'delete');
  });

  test('coordinator honesty flags stay false after a successful preflight', () {
    final coordinator = ReleaseComplianceCoordinator(store: StoreKind.web);
    final report = coordinator.runPreflight(
      capabilities: ComplianceFixtures.studioCapabilities(
        includeCommercialRisk: false,
      ),
    );
    expect(report.codeLayerPreflightPassed, isTrue);
    expect(coordinator.v022Claimed, isFalse);
    expect(coordinator.networkRequestCount, 0);
    expect(coordinator.liveVendorConnected, isFalse);
  });
}
