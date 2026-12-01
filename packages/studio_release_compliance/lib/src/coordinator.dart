/// Orchestrates privacy-manifest preflight, crash-telemetry consent,
/// and region policy hooks. Honesty flags stay false: this is not a
/// V-022 qualification and not a live store or vendor session.
library;

import 'crash_reporter.dart';
import 'fixtures.dart';
import 'manifest.dart';
import 'region_policy.dart';

final class ReleaseComplianceCoordinator {
  ReleaseComplianceCoordinator({
    this.region = ComplianceRegion.us,
    this.store = StoreKind.appleAppStore,
    CrashReporterPort? crash,
    RegionPolicyCatalog? catalog,
    PrivacyManifestChecker? checker,
  }) : crash = crash ?? InMemoryFakeCrashReporter(),
       catalog = catalog ?? const RegionPolicyCatalog(),
       checker = checker ?? const PrivacyManifestChecker();

  ComplianceRegion region;
  StoreKind store;
  final CrashReporterPort crash;
  final RegionPolicyCatalog catalog;
  final PrivacyManifestChecker checker;
  ManifestConsistencyReport? lastReport;
  DataSubjectRequest? lastSubjectRequest;

  bool get v022Claimed => false;
  bool get liveStoreSubmitted => false;
  bool get liveVendorConnected => crash.liveVendorConnected;
  int get networkRequestCount => crash.networkRequestCount;
  RegionPolicy get policy => catalog.policyFor(region);

  ManifestConsistencyReport runPreflight({
    StorePrivacyManifest? manifest,
    List<DeclaredRuntimeCapability>? capabilities,
  }) {
    lastReport = checker.check(
      manifest: manifest ?? ComplianceFixtures.consistentManifest(store),
      capabilities: capabilities ?? ComplianceFixtures.studioCapabilities(),
    );
    return lastReport!;
  }

  Never markStoreReviewPassed() {
    final report = lastReport ?? runPreflight();
    return checker.markStoreReviewPassed(report);
  }

  void assertCloudAiAllowed() => catalog.assertCloudAiAllowed(region);

  Never claimStoreDistributionReady() =>
      catalog.assertStoreDistributionAllowed(region);

  DataSubjectRequest requestExport() {
    lastSubjectRequest = catalog.requestExport(region);
    return lastSubjectRequest!;
  }

  DataSubjectRequest requestDeletion() {
    lastSubjectRequest = catalog.requestDeletion(region);
    return lastSubjectRequest!;
  }
}
