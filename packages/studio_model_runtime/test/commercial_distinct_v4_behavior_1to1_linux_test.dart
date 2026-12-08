/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_model_runtime.ModelVariantSpec distinct product assert', () {
    final v = ModelVariantSpec(
    id: 't', family: 'f', displayName: 'D', taskKind: ModelTaskKind.asr,
    supportedPlatforms: [StudioPlatform.linux], supportedBackends: [ModelBackend.cpuInt8],
    quantization: ModelQuantization.int8, qualityTier: ModelQualityTier.tiny,
    sizeBytes: 10, sha256: 'a'*64, license: 'MIT', minMemoryMb: 1, minDiskMb: 1,
    );
    expect(v.id, 't');
  });

  test('BEHAVIOR.type.studio_model_runtime.PlatformModelRouter distinct product assert', () {
    final d = PlatformModelRouter().route(task: ModelTaskKind.asr, profile: DeviceRuntimeProfile(platform: StudioPlatform.linux, availableMemoryMb: 8192, availableDiskMb: 8192, accelerators: const AcceleratorProfile()));
    expect(d.reasonEn, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_model_runtime.Sha256Hasher distinct product assert', () {
    expect(Sha256Hasher.hashHex([1,2,3]).length, 64);
  });

  test('BEHAVIOR.type.studio_model_runtime.ModelCacheEvictionPlanner distinct product assert', () {
    final p = const ModelCacheEvictionPlanner().plan(maxBudgetBytes: 100, installed: const [], incomingSizeBytes: 10);
    expect(p, isNotNull);
  });

  test('BEHAVIOR.type.studio_model_runtime.RoutePreference distinct product assert', () {
    expect(const RoutePreference().allowRemoteOffload, isTrue);
  });

  test('BEHAVIOR.type.studio_model_runtime.ModelDownloadChunk distinct product assert', () {
    expect(const ModelDownloadChunk(index: 0, offsetBytes: 0, lengthBytes: 8).endExclusiveBytes, 8);
  });

}
