/// Device and peer capability profiles used by the runtime router.
/// Web-safe: this library does not import the dart IO library.
library;

import 'enums.dart';

/// Hardware-acceleration flags. Missing flags are treated as absent,
/// never as an implicit "probably supported".
final class AcceleratorProfile {
  const AcceleratorProfile({
    this.hasMetal = false,
    this.hasCoreMl = false,
    this.hasDirectMl = false,
    this.hasCuda = false,
    this.hasVulkan = false,
    this.hasNnapi = false,
    this.hasWebGpu = false,
    this.hasWasmSimd = false,
  });

  final bool hasMetal;
  final bool hasCoreMl;
  final bool hasDirectMl;
  final bool hasCuda;
  final bool hasVulkan;
  final bool hasNnapi;
  final bool hasWebGpu;
  final bool hasWasmSimd;

  /// Core ML / Metal backend requires a Core ML runtime.
  /// Metal alone is not enough to claim `coremlMetal`.
  bool get supportsCoreMlMetal => hasCoreMl;

  Map<String, Object?> toJson() => {
        'hasCoreMl': hasCoreMl,
        'hasCuda': hasCuda,
        'hasDirectMl': hasDirectMl,
        'hasMetal': hasMetal,
        'hasNnapi': hasNnapi,
        'hasVulkan': hasVulkan,
        'hasWasmSimd': hasWasmSimd,
        'hasWebGpu': hasWebGpu,
      };
}

/// An in-session desktop peer that may accept a remote offload.
final class OnlinePeerCapability {
  const OnlinePeerCapability({
    required this.peerId,
    required this.platform,
    required this.availableMemoryMb,
    required this.availableDiskMb,
    this.supportedTasks = const {},
    this.supportedBackends = const {},
    this.isOnline = true,
    this.isSchedulable = true,
  });

  final String peerId;
  final StudioPlatform platform;
  final int availableMemoryMb;
  final int availableDiskMb;
  final Set<ModelTaskKind> supportedTasks;
  final Set<ModelBackend> supportedBackends;
  final bool isOnline;
  final bool isSchedulable;

  bool get canAcceptOffload =>
      isOnline && isSchedulable && platform.isDesktop;

  bool supportsTask(ModelTaskKind task) =>
      supportedTasks.isEmpty || supportedTasks.contains(task);

  Map<String, Object?> toJson() => {
        'availableDiskMb': availableDiskMb,
        'availableMemoryMb': availableMemoryMb,
        'isOnline': isOnline,
        'isSchedulable': isSchedulable,
        'peerId': peerId,
        'platform': platform.name,
        'supportedBackends': [
          for (final backend
              in (supportedBackends.toList()..sort((a, b) => a.name.compareTo(b.name))))
            backend.name,
        ],
        'supportedTasks': [
          for (final task
              in (supportedTasks.toList()..sort((a, b) => a.name.compareTo(b.name))))
            task.name,
        ],
      };
}

/// Snapshot of the local device used as router input.
final class DeviceRuntimeProfile {
  const DeviceRuntimeProfile({
    required this.platform,
    required this.availableMemoryMb,
    required this.availableDiskMb,
    this.accelerators = const AcceleratorProfile(),
    this.batteryLevelPercent,
    this.isCharging = false,
    this.thermalState = ThermalState.nominal,
    this.onlinePeers = const [],
  });

  final StudioPlatform platform;
  final int availableMemoryMb;
  final int availableDiskMb;
  final AcceleratorProfile accelerators;
  final int? batteryLevelPercent;
  final bool isCharging;
  final ThermalState thermalState;
  final List<OnlinePeerCapability> onlinePeers;

  bool get isMobile => platform.isMobile;

  /// Battery gate: at or below 15% and not charging, on mobile only.
  /// A missing battery reading does not trigger the gate.
  bool get isLowBatteryGated =>
      isMobile &&
      !isCharging &&
      batteryLevelPercent != null &&
      batteryLevelPercent! <= lowBatteryThresholdPercent;

  /// Thermal gate: `serious` or `critical` on mobile only.
  bool get isThermalGated =>
      isMobile &&
      (thermalState == ThermalState.serious ||
          thermalState == ThermalState.critical);

  /// `fair` thermal state forces a lighter local variant but still
  /// allows on-device inference.
  bool get preferLighterVariant =>
      isMobile ||
      platform.isWeb ||
      thermalState == ThermalState.fair;

  Map<String, Object?> toJson() => {
        'accelerators': accelerators.toJson(),
        'availableDiskMb': availableDiskMb,
        'availableMemoryMb': availableMemoryMb,
        'batteryLevelPercent': batteryLevelPercent,
        'isCharging': isCharging,
        'onlinePeers': [for (final peer in onlinePeers) peer.toJson()],
        'platform': platform.name,
        'thermalState': thermalState.name,
      };
}

/// Mobile low-battery threshold, inclusive, when the device is not charging.
const int lowBatteryThresholdPercent = 15;
