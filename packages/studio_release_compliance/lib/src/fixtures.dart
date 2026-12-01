/// Default code-layer fixtures for a Studio preflight. They include
/// honest commercial-risk artifacts (GPL FFmpeg, ungranted weights)
/// so a store review can never be marked passed.
library;

import 'manifest.dart';

final class ComplianceFixtures {
  const ComplianceFixtures();

  static const fileTimestampApi = 'NSPrivacyAccessedAPICategoryFileTimestamp';
  static const userDefaultsApi = 'NSPrivacyAccessedAPICategoryUserDefaults';
  static const diskSpaceApi = 'NSPrivacyAccessedAPICategoryDiskSpace';

  static List<DeclaredRuntimeCapability> studioCapabilities({
    bool includeCommercialRisk = true,
  }) {
    return [
      DeclaredRuntimeCapability(
        id: 'telemetry-crash',
        kind: CapabilityKind.telemetry,
        collects: {
          CollectedDataCategory.crashLogs,
          CollectedDataCategory.diagnostics,
        },
      ),
      DeclaredRuntimeCapability(
        id: 'sdk-ffmpeg',
        kind: CapabilityKind.sdk,
        collects: const {},
        requiredReasonApis: const {fileTimestampApi, diskSpaceApi},
        licenseStatus: includeCommercialRisk ? 'unknown' : 'allowed',
        licenseDisposition: includeCommercialRisk
            ? 'allow_with_warning'
            : 'allow',
      ),
      DeclaredRuntimeCapability(
        id: 'model-pack-weights',
        kind: CapabilityKind.modelPack,
        collects: const {},
        licenseStatus: includeCommercialRisk ? 'unknown' : 'allowed',
        licenseDisposition: includeCommercialRisk
            ? 'allow_with_warning'
            : 'allow',
      ),
      DeclaredRuntimeCapability(
        id: 'entitlement-iap',
        kind: CapabilityKind.storeEntitlement,
        collects: {CollectedDataCategory.purchaseHistory},
        requiresInAppPurchases: true,
      ),
      DeclaredRuntimeCapability(
        id: 'connector-cloud-ai',
        kind: CapabilityKind.connector,
        collects: {CollectedDataCategory.userContent},
        exportsUserData: true,
        exportEncrypted: true,
      ),
    ];
  }

  static StorePrivacyManifest consistentManifest(StoreKind store) {
    return StorePrivacyManifest(
      store: store,
      declaredCapabilityIds: {
        'telemetry-crash',
        'sdk-ffmpeg',
        'model-pack-weights',
        'entitlement-iap',
        'connector-cloud-ai',
        'internetClient',
        'microphone',
      },
      declaredCategories: {
        CollectedDataCategory.crashLogs,
        CollectedDataCategory.diagnostics,
        CollectedDataCategory.purchaseHistory,
        CollectedDataCategory.userContent,
      },
      declaredRequiredReasonApis: const {
        fileTimestampApi,
        userDefaultsApi,
        diskSpaceApi,
      },
      declaresUserDataExport: true,
      declaresExportEncryption: true,
      declaresInAppPurchases: true,
      microsoftCapabilities: const {'internetClient'},
      webPermissions: const {'microphone'},
    );
  }
}
