import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// ADR 0607 — cover catalogued model_runtime surfaces with real fixtures.
void main() {
  test('L0607 ModelVariantSpec identity fields', () {
    final v = testVariant();
    expect(v.id, 'test-tiny-int8');
    expect(v.taskKind, ModelTaskKind.asr);
    expect(v.sizeBytes, greaterThan(0));
  });

  test('L0607 ModelVariantSpec validate empty id', () {
    final v = testVariant(id: ' ');
    final issues = v.validate();
    expect(issues, isNotEmpty);
    expect(issues.any((i) => i.code == 'MISSING_MODEL_ID'), isTrue);
  });

  test('L0607 DeviceRuntimeProfile desktop memory', () {
    final d = desktop(availableMemoryMb: 4096);
    expect(d.platform, StudioPlatform.linux);
    expect(d.availableMemoryMb, 4096);
  });

  test('L0607 DeviceRuntimeProfile mobile distinct from desktop', () {
    expect(mobile().availableMemoryMb, lessThan(desktop().availableMemoryMb));
  });

  test('L0607 AcceleratorProfile flags default false', () {
    const a = AcceleratorProfile();
    expect(a.hasCuda, isFalse);
    expect(a.hasVulkan, isFalse);
  });

  test('L0607 PlatformModelRouter routes ASR task', () {
    final router = PlatformModelRouter();
    final decision = router.route(
      task: ModelTaskKind.asr,
      profile: desktop(availableMemoryMb: 8192, availableDiskMb: 8192),
    );
    expect(decision, isNotNull);
    expect(decision.reasonEn, isNotEmpty);
  });

  test('L0607 PlatformModelRouter unknown model id degrades', () {
    final router = PlatformModelRouter();
    final decision = router.route(
      task: ModelTaskKind.asr,
      profile: desktop(),
      preference: const RoutePreference(requestedModelId: 'no-such-model'),
    );
    expect(decision.isAvailable, isFalse);
  });

  test('L0607 ModelCacheEvictionPlanner plans under budget', () {
    const planner = ModelCacheEvictionPlanner();
    final plan = planner.plan(
      maxBudgetBytes: 100 * 1024 * 1024,
      installed: [
        InstalledModelEntry(
          modelId: 'a',
          sizeBytes: 50 * 1024 * 1024,
          lastUsedAt: DateTime.utc(2026, 1, 1),
        ),
        InstalledModelEntry(
          modelId: 'b',
          sizeBytes: 80 * 1024 * 1024,
          lastUsedAt: DateTime.utc(2026, 1, 2),
        ),
      ],
      incomingSizeBytes: 40 * 1024 * 1024,
    );
    expect(plan.evictModelIds, isNotEmpty);
  });

  test('L0607 Official catalog variants non-empty', () {
    expect(officialCatalogVariants(), isNotEmpty);
  });

  test('L0607 RoutePreference defaults allow remote offload', () {
    const p = RoutePreference();
    expect(p.allowRemoteOffload, isTrue);
  });

  test('L0607 StudioPlatform values include linux and web', () {
    expect(StudioPlatform.values, contains(StudioPlatform.linux));
    expect(StudioPlatform.values, contains(StudioPlatform.web));
  });

  test('L0607 ModelBackend values are distinct', () {
    expect(ModelBackend.values.length, greaterThan(1));
  });

  test('L0607 ModelQuantization int8 distinct from fp16', () {
    expect(ModelQuantization.int8, isNot(ModelQuantization.fp16));
  });

  test('L0607 Sha256Hasher digests deterministically', () {
    final a = Sha256Hasher.hashHex([1, 2, 3]);
    final b = Sha256Hasher.hashHex([1, 2, 3]);
    expect(a, b);
    expect(a.length, 64);
  });

  test('L0607 ModelDownloadChunk range fields', () {
    const c = ModelDownloadChunk(index: 0, offsetBytes: 0, lengthBytes: 1024);
    expect(c.lengthBytes, 1024);
    expect(c.endExclusiveBytes, 1024);
    expect(c.isLegallyComplete, isFalse);
  });

  test('L0607 OnlinePeerCapability identity', () {
    const p = OnlinePeerCapability(
      peerId: 'p1',
      platform: StudioPlatform.linux,
      availableMemoryMb: 4096,
      availableDiskMb: 4096,
      supportedBackends: {ModelBackend.cpuInt8},
    );
    expect(p.peerId, 'p1');
    expect(p.canAcceptOffload, isTrue);
  });
}
