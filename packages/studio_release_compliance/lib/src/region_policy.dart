/// Deterministic region and age/compliance policy fixtures.
/// These do not register a store listing or authorize a live
/// regional rollout.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

enum ComplianceRegion { us, eu, uk, jp, cn }

final class RegionPolicy {
  const RegionPolicy({
    required this.region,
    required this.label,
    required this.telemetryDefaultOptIn,
    required this.cloudAiAvailable,
    required this.storeRestricted,
    required this.rightToDelete,
    required this.rightToExportData,
    this.storeDistributionReady = false,
    this.notes = '',
  });

  final ComplianceRegion region;
  final String label;
  final bool telemetryDefaultOptIn;
  final bool cloudAiAvailable;
  final bool storeRestricted;
  final bool rightToDelete;
  final bool rightToExportData;
  final bool storeDistributionReady;
  final String notes;
}

final class DataSubjectRequest {
  const DataSubjectRequest({
    required this.kind,
    required this.region,
    required this.status,
  });

  final String kind;
  final ComplianceRegion region;
  final String status;
}

final class RegionPolicyCatalog {
  const RegionPolicyCatalog();

  static const List<RegionPolicy> all = [
    RegionPolicy(
      region: ComplianceRegion.us,
      label: 'United States',
      telemetryDefaultOptIn: false,
      cloudAiAvailable: true,
      storeRestricted: false,
      rightToDelete: true,
      rightToExportData: true,
      notes: 'US store listing is still a code-layer checklist only.',
    ),
    RegionPolicy(
      region: ComplianceRegion.eu,
      label: 'European Union (GDPR)',
      telemetryDefaultOptIn: false,
      cloudAiAvailable: true,
      storeRestricted: false,
      rightToDelete: true,
      rightToExportData: true,
      notes: 'GDPR consent is required; telemetry stays opt-in.',
    ),
    RegionPolicy(
      region: ComplianceRegion.uk,
      label: 'United Kingdom (UK GDPR)',
      telemetryDefaultOptIn: false,
      cloudAiAvailable: true,
      storeRestricted: false,
      rightToDelete: true,
      rightToExportData: true,
      notes: 'UK GDPR consent is required; telemetry stays opt-in.',
    ),
    RegionPolicy(
      region: ComplianceRegion.jp,
      label: 'Japan (APPI)',
      telemetryDefaultOptIn: false,
      cloudAiAvailable: true,
      storeRestricted: false,
      rightToDelete: true,
      rightToExportData: true,
      notes: 'APPI rights hooks are local; no live vendor erasure.',
    ),
    RegionPolicy(
      region: ComplianceRegion.cn,
      label: 'China (restricted / excluded store)',
      telemetryDefaultOptIn: false,
      cloudAiAvailable: false,
      storeRestricted: true,
      rightToDelete: true,
      rightToExportData: true,
      notes:
          'CN store distribution and cloud AI stay restricted in this fixture.',
    ),
  ];

  RegionPolicy policyFor(ComplianceRegion region) =>
      all.firstWhere((item) => item.region == region);

  void assertCloudAiAllowed(ComplianceRegion region) {
    final policy = policyFor(region);
    if (!policy.cloudAiAvailable) {
      throw StudioException(regionCloudAiUnavailable, region.name);
    }
  }

  Never assertStoreDistributionAllowed(ComplianceRegion region) {
    final policy = policyFor(region);
    if (policy.storeRestricted) {
      throw StudioException(regionStoreRestricted, region.name);
    }
    throw StudioException(storeComplianceUnverifiedInStore, region.name);
  }

  DataSubjectRequest requestExport(ComplianceRegion region) {
    final policy = policyFor(region);
    if (!policy.rightToExportData) {
      throw StudioException(regionStoreRestricted, '${region.name}:export');
    }
    return DataSubjectRequest(
      kind: 'export',
      region: region,
      status: 'recorded-locally-not-submitted-to-vendor',
    );
  }

  DataSubjectRequest requestDeletion(ComplianceRegion region) {
    final policy = policyFor(region);
    if (!policy.rightToDelete) {
      throw StudioException(regionStoreRestricted, '${region.name}:delete');
    }
    return DataSubjectRequest(
      kind: 'delete',
      region: region,
      status: 'recorded-locally-not-submitted-to-vendor',
    );
  }
}
