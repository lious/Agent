import 'package:studio_model_runtime/studio_model_runtime.dart';

const String shaA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const String shaB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const String shaC =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';
const String shaD =
    'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';

ModelVariantSpec testVariant({
  String id = 'test-tiny-int8',
  String family = 'test',
  String displayName = 'Test tiny int8',
  ModelTaskKind taskKind = ModelTaskKind.asr,
  List<StudioPlatform>? platforms,
  List<ModelBackend>? backends,
  ModelQuantization quantization = ModelQuantization.int8,
  ModelQualityTier qualityTier = ModelQualityTier.tiny,
  int sizeBytes = 10 * 1024 * 1024,
  String sha256 = shaA,
  String license = 'MIT',
  int minMemoryMb = 256,
  int minDiskMb = 16,
  String notes = '',
  String sourceUrl = '',
}) {
  return ModelVariantSpec(
    id: id,
    family: family,
    displayName: displayName,
    taskKind: taskKind,
    supportedPlatforms: platforms ?? officialRoutingPlatforms,
    supportedBackends: backends ?? officialRoutingBackends,
    quantization: quantization,
    qualityTier: qualityTier,
    sizeBytes: sizeBytes,
    sha256: sha256,
    license: license,
    minMemoryMb: minMemoryMb,
    minDiskMb: minDiskMb,
    notes: notes,
    sourceUrl: sourceUrl,
  );
}

DeviceRuntimeProfile desktop({
  StudioPlatform platform = StudioPlatform.linux,
  int availableMemoryMb = 8192,
  int availableDiskMb = 8192,
  bool hasCuda = false,
  bool hasVulkan = false,
  bool hasDirectMl = false,
  bool hasCoreMl = false,
  bool hasMetal = false,
  List<OnlinePeerCapability> onlinePeers = const [],
}) {
  return DeviceRuntimeProfile(
    platform: platform,
    availableMemoryMb: availableMemoryMb,
    availableDiskMb: availableDiskMb,
    accelerators: AcceleratorProfile(
      hasCuda: hasCuda,
      hasVulkan: hasVulkan,
      hasDirectMl: hasDirectMl,
      hasCoreMl: hasCoreMl,
      hasMetal: hasMetal,
    ),
    onlinePeers: onlinePeers,
  );
}

DeviceRuntimeProfile mobile({
  StudioPlatform platform = StudioPlatform.android,
  int availableMemoryMb = 2048,
  int availableDiskMb = 4096,
  bool hasNnapi = false,
  bool hasCoreMl = false,
  bool hasMetal = false,
  int? batteryLevelPercent = 80,
  bool isCharging = false,
  ThermalState thermalState = ThermalState.nominal,
  List<OnlinePeerCapability> onlinePeers = const [],
}) {
  return DeviceRuntimeProfile(
    platform: platform,
    availableMemoryMb: availableMemoryMb,
    availableDiskMb: availableDiskMb,
    accelerators: AcceleratorProfile(
      hasNnapi: hasNnapi,
      hasCoreMl: hasCoreMl,
      hasMetal: hasMetal,
    ),
    batteryLevelPercent: batteryLevelPercent,
    isCharging: isCharging,
    thermalState: thermalState,
    onlinePeers: onlinePeers,
  );
}

DeviceRuntimeProfile webDevice({
  int availableMemoryMb = 2048,
  int availableDiskMb = 2048,
  bool hasWebGpu = false,
  bool hasWasmSimd = false,
  List<OnlinePeerCapability> onlinePeers = const [],
}) {
  return DeviceRuntimeProfile(
    platform: StudioPlatform.web,
    availableMemoryMb: availableMemoryMb,
    availableDiskMb: availableDiskMb,
    accelerators: AcceleratorProfile(
      hasWebGpu: hasWebGpu,
      hasWasmSimd: hasWasmSimd,
    ),
    onlinePeers: onlinePeers,
  );
}

OnlinePeerCapability desktopPeer({
  String peerId = 'peer-desktop',
  StudioPlatform platform = StudioPlatform.linux,
  int availableMemoryMb = 16384,
  int availableDiskMb = 16384,
  Set<ModelTaskKind> supportedTasks = const {},
  Set<ModelBackend> supportedBackends = const {
    ModelBackend.cuda,
    ModelBackend.cpuInt8,
  },
  bool isOnline = true,
  bool isSchedulable = true,
}) {
  return OnlinePeerCapability(
    peerId: peerId,
    platform: platform,
    availableMemoryMb: availableMemoryMb,
    availableDiskMb: availableDiskMb,
    supportedTasks: supportedTasks,
    supportedBackends: supportedBackends,
    isOnline: isOnline,
    isSchedulable: isSchedulable,
  );
}
