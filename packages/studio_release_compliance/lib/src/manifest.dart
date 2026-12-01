/// Declarative store privacy-manifest models and a deterministic
/// consistency checker. This is a code-layer preflight, not a live
/// App Store / Play / Microsoft / Web store submission.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

enum StoreKind { appleAppStore, googlePlay, microsoftStore, web }

enum CollectedDataCategory {
  crashLogs,
  diagnostics,
  identifiers,
  purchaseHistory,
  userContent,
  audio,
  photos,
  location,
  contacts,
}

enum CapabilityKind { sdk, connector, telemetry, modelPack, storeEntitlement }

final class DeclaredRuntimeCapability {
  DeclaredRuntimeCapability({
    required this.id,
    required this.kind,
    required Set<CollectedDataCategory> collects,
    Set<String> requiredReasonApis = const {},
    this.exportsUserData = false,
    this.exportEncrypted = false,
    this.requiresInAppPurchases = false,
    this.licenseStatus = 'allowed',
    this.licenseDisposition = 'allow',
    Set<String> requiredStoreEntitlements = const {},
  }) : collects = Set.unmodifiable(collects),
       requiredReasonApis = Set.unmodifiable(requiredReasonApis),
       requiredStoreEntitlements = Set.unmodifiable(
         requiredStoreEntitlements,
       ) {
    requireId(id);
  }

  final String id;
  final CapabilityKind kind;
  final Set<CollectedDataCategory> collects;
  final Set<String> requiredReasonApis;
  final bool exportsUserData;
  final bool exportEncrypted;
  final bool requiresInAppPurchases;
  final String licenseStatus;
  final String licenseDisposition;
  final Set<String> requiredStoreEntitlements;

  bool get carriesCommercialRisk =>
      licenseStatus == 'unknown' ||
      licenseStatus == 'missing' ||
      licenseStatus == 'restricted' ||
      licenseDisposition == 'allow_with_warning';
}

final class StorePrivacyManifest {
  StorePrivacyManifest({
    required this.store,
    required Set<String> declaredCapabilityIds,
    required Set<CollectedDataCategory> declaredCategories,
    Set<String> declaredRequiredReasonApis = const {},
    this.declaresUserDataExport = false,
    this.declaresExportEncryption = false,
    this.declaresInAppPurchases = false,
    Set<String> microsoftCapabilities = const {},
    Set<String> webPermissions = const {},
  }) : declaredCapabilityIds = Set.unmodifiable(declaredCapabilityIds),
       declaredCategories = Set.unmodifiable(declaredCategories),
       declaredRequiredReasonApis = Set.unmodifiable(
         declaredRequiredReasonApis,
       ),
       microsoftCapabilities = Set.unmodifiable(microsoftCapabilities),
       webPermissions = Set.unmodifiable(webPermissions);

  final StoreKind store;
  final Set<String> declaredCapabilityIds;
  final Set<CollectedDataCategory> declaredCategories;
  final Set<String> declaredRequiredReasonApis;
  final bool declaresUserDataExport;
  final bool declaresExportEncryption;
  final bool declaresInAppPurchases;
  final Set<String> microsoftCapabilities;
  final Set<String> webPermissions;
}

final class ManifestConsistencyReport {
  const ManifestConsistencyReport({
    required this.consistent,
    required this.commercialRiskPresent,
    required this.codeLayerPreflightPassed,
    required this.findings,
    this.storeReviewPassed = false,
    this.liveStoreSubmitted = false,
    this.v022Claimed = false,
  });

  final bool consistent;
  final bool commercialRiskPresent;
  final bool codeLayerPreflightPassed;
  final bool storeReviewPassed;
  final bool liveStoreSubmitted;
  final bool v022Claimed;
  final List<StudioException> findings;
}

final class PrivacyManifestChecker {
  const PrivacyManifestChecker();

  ManifestConsistencyReport check({
    required StorePrivacyManifest manifest,
    required List<DeclaredRuntimeCapability> capabilities,
  }) {
    final findings = <StudioException>[];
    var commercialRisk = false;
    for (final cap in capabilities) {
      if (cap.carriesCommercialRisk) commercialRisk = true;
      if (!manifest.declaredCapabilityIds.contains(cap.id)) {
        findings.add(StudioException(privacyUndeclaredCapability, cap.id));
      }
      for (final category in cap.collects) {
        if (!manifest.declaredCategories.contains(category)) {
          findings.add(
            StudioException(
              privacyUndeclaredCapability,
              '${cap.id}:${category.name}',
            ),
          );
        }
      }
      for (final api in cap.requiredReasonApis) {
        if (!manifest.declaredRequiredReasonApis.contains(api)) {
          findings.add(
            StudioException(privacyRequiredReasonMissing, '${cap.id}:$api'),
          );
        }
      }
      if (cap.exportsUserData) {
        if (!manifest.declaresUserDataExport) {
          findings.add(
            StudioException(privacyUndeclaredCapability, '${cap.id}:export'),
          );
        }
        if (cap.exportEncrypted != manifest.declaresExportEncryption) {
          findings.add(
            StudioException(privacyExportEncryptionMismatch, cap.id),
          );
        }
      }
      if (cap.requiresInAppPurchases && !manifest.declaresInAppPurchases) {
        findings.add(StudioException(storeEntitlementMismatch, cap.id));
      }
      for (final entitlement in cap.requiredStoreEntitlements) {
        final declared = switch (manifest.store) {
          StoreKind.microsoftStore => manifest.microsoftCapabilities.contains(
            entitlement,
          ),
          StoreKind.web => manifest.webPermissions.contains(entitlement),
          StoreKind.appleAppStore ||
          StoreKind.googlePlay => manifest.declaredCapabilityIds.contains(
            entitlement,
          ),
        };
        if (!declared) {
          findings.add(
            StudioException(
              storeEntitlementMismatch,
              '${cap.id}:$entitlement',
            ),
          );
        }
      }
    }
    return ManifestConsistencyReport(
      consistent: findings.isEmpty,
      commercialRiskPresent: commercialRisk,
      codeLayerPreflightPassed: findings.isEmpty,
      storeReviewPassed: false,
      liveStoreSubmitted: false,
      v022Claimed: false,
      findings: List.unmodifiable(findings),
    );
  }

  Never markStoreReviewPassed(ManifestConsistencyReport report) {
    if (report.commercialRiskPresent) {
      throw const StudioException(commercialRiskBlocksStorePass, 'storeReview');
    }
    throw const StudioException(
      storeComplianceUnverifiedInStore,
      'storeReview',
    );
  }
}
