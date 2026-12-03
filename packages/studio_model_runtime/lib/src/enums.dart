/// Shared enumerations for the model-runtime catalog and router.
/// Web-safe: this library does not import the dart IO library.
library;

/// Task family a catalog variant can serve.
enum ModelTaskKind {
  asr,
  visionTracking,
  portraitMatting,
}

/// Six Studio client platforms used by the runtime router.
enum StudioPlatform {
  macos,
  windows,
  linux,
  ios,
  android,
  web,
}

/// Declared runtime backends a variant may be routed to.
///
/// These are catalog routing labels, not a claim that a converted
/// binary for every backend is bundled in this package.
enum ModelBackend {
  coremlMetal,
  directml,
  cuda,
  vulkan,
  nnapi,
  cpuInt8,
  webGpu,
  wasm,
  remotePeerOffload,
}

/// Declared numeric precision of a catalog variant.
enum ModelQuantization {
  int8,
  fp16,
  fp32,
}

/// Quality / size grade used when ranking variants.
enum ModelQualityTier {
  tiny,
  base,
  small,
  standard,
}

/// Mobile or laptop thermal state reported by the device profile.
enum ThermalState {
  nominal,
  fair,
  serious,
  critical,
}

/// Outcome of [PlatformModelRouter.route].
enum RouteAvailability {
  local,
  remoteOffload,
  unavailable,
}

/// Stable degrade / gate codes. Wire form is the screaming-snake name.
enum RouteDegradeCode {
  none,
  thermalThrottled,
  lowBatteryGated,
  insufficientMemory,
  insufficientDisk,
  noSupportedBackend,
  noOnlineDesktopPeer,
  noMatchingVariant,
}

/// Result status of a disk-budget eviction plan.
enum CachePlanCode {
  ok,
  alreadyInstalled,
  insufficientBudget,
  invalidArgument,
}

/// Extension helpers for stable wire names and ranking.
extension ModelQualityTierRank on ModelQualityTier {
  /// Higher means a larger / higher-quality grade.
  int get rank => switch (this) {
        ModelQualityTier.tiny => 0,
        ModelQualityTier.base => 1,
        ModelQualityTier.small => 2,
        ModelQualityTier.standard => 2,
      };
}

extension ModelQuantizationRank on ModelQuantization {
  /// Higher means more numeric precision.
  int get precisionRank => switch (this) {
        ModelQuantization.int8 => 0,
        ModelQuantization.fp16 => 1,
        ModelQuantization.fp32 => 2,
      };
}

extension RouteDegradeCodeWire on RouteDegradeCode {
  /// Stable screaming-snake code used in decisions and tests.
  String get wireCode => switch (this) {
        RouteDegradeCode.none => 'NONE',
        RouteDegradeCode.thermalThrottled => 'THERMAL_THROTTLED',
        RouteDegradeCode.lowBatteryGated => 'LOW_BATTERY_GATED',
        RouteDegradeCode.insufficientMemory => 'INSUFFICIENT_MEMORY',
        RouteDegradeCode.insufficientDisk => 'INSUFFICIENT_DISK',
        RouteDegradeCode.noSupportedBackend => 'NO_SUPPORTED_BACKEND',
        RouteDegradeCode.noOnlineDesktopPeer => 'NO_ONLINE_DESKTOP_PEER',
        RouteDegradeCode.noMatchingVariant => 'NO_MATCHING_VARIANT',
      };

  static RouteDegradeCode fromWire(String code) {
    for (final value in RouteDegradeCode.values) {
      if (value.wireCode == code || value.name == code) {
        return value;
      }
    }
    throw FormatException('Unknown RouteDegradeCode: $code');
  }
}

extension CachePlanCodeWire on CachePlanCode {
  String get wireCode => switch (this) {
        CachePlanCode.ok => 'OK',
        CachePlanCode.alreadyInstalled => 'ALREADY_INSTALLED',
        CachePlanCode.insufficientBudget => 'INSUFFICIENT_BUDGET',
        CachePlanCode.invalidArgument => 'INVALID_ARGUMENT',
      };

  static CachePlanCode fromWire(String code) {
    for (final value in CachePlanCode.values) {
      if (value.wireCode == code || value.name == code) {
        return value;
      }
    }
    throw FormatException('Unknown CachePlanCode: $code');
  }
}

extension StudioPlatformOps on StudioPlatform {
  /// Desktop platforms that may accept a remote offload.
  bool get isDesktop =>
      this == StudioPlatform.macos ||
      this == StudioPlatform.windows ||
      this == StudioPlatform.linux;

  /// Mobile platforms that apply battery and thermal gates.
  bool get isMobile =>
      this == StudioPlatform.ios || this == StudioPlatform.android;

  bool get isWeb => this == StudioPlatform.web;
}

/// SPDX license identifiers accepted by manifest validation.
/// Unknown or blank licenses are rejected so a catalog cannot launder
/// an unspecified grant as an open license.
const Set<String> allowedSpdxLicenses = {
  'MIT',
  'Apache-2.0',
  'BSD-2-Clause',
  'BSD-3-Clause',
  'ISC',
};
