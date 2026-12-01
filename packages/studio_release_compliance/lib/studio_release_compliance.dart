/// Increment 4.82 store-release compliance, privacy-manifest
/// consistency, crash-reporting port, and region policy fixtures.
/// Web-safe: this library does not import dart:io. It does not call
/// a live store or crash vendor, and it does not claim V-022.
/// Official I-054 PermissionBroker / PrivacyService and I-058
/// ReleaseQualifier are not rewritten here.
library;

export 'src/codes.dart';
export 'src/coordinator.dart';
export 'src/crash_reporter.dart';
export 'src/fixtures.dart';
export 'src/manifest.dart';
export 'src/region_policy.dart';
