import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  final router = PlatformModelRouter(catalog: ModelCatalog.official());

  group('six-platform routing matrix', () {
    test('macOS prefers coremlMetal and falls back to cpuInt8', () {
      final metal = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(
          platform: StudioPlatform.macos,
          hasCoreMl: true,
          hasMetal: true,
        ),
      );
      expect(metal.isAvailable, isTrue);
      expect(metal.availability, RouteAvailability.local);
      expect(metal.selectedBackend, ModelBackend.coremlMetal);
      expect(metal.offloadToPeer, isFalse);
      expect(metal.selectedVariant, isNotNull);
      // Desktop prefers higher quality when memory allows.
      expect(metal.selectedVariant!.qualityTier, ModelQualityTier.small);
      expect(metal.reasonZh, contains('Core ML/Metal'));
      expect(metal.reasonEn, contains('Core ML/Metal'));

      final cpu = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(platform: StudioPlatform.macos),
      );
      expect(cpu.selectedBackend, ModelBackend.cpuInt8);
      expect(cpu.selectedVariant!.quantization, ModelQuantization.int8);
    });

    test('macOS does not claim coremlMetal from Metal without Core ML', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(
          platform: StudioPlatform.macos,
          hasMetal: true,
          hasCoreMl: false,
        ),
      );
      expect(decision.selectedBackend, ModelBackend.cpuInt8);
    });

    test('iOS prefers coremlMetal and automatically selects a light int8 tier', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          platform: StudioPlatform.ios,
          hasCoreMl: true,
          hasMetal: true,
          availableMemoryMb: 2048,
        ),
      );
      expect(decision.selectedBackend, ModelBackend.coremlMetal);
      expect(decision.selectedVariant!.qualityTier, ModelQualityTier.tiny);
      expect(decision.selectedVariant!.quantization, ModelQuantization.int8);
    });

    test('Windows prefers DirectML, then CUDA, then cpuInt8', () {
      final directMl = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(
          platform: StudioPlatform.windows,
          hasDirectMl: true,
          hasCuda: true,
        ),
      );
      expect(directMl.selectedBackend, ModelBackend.directml);

      final cuda = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(platform: StudioPlatform.windows, hasCuda: true),
      );
      expect(cuda.selectedBackend, ModelBackend.cuda);

      final cpu = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(platform: StudioPlatform.windows),
      );
      expect(cpu.selectedBackend, ModelBackend.cpuInt8);
    });

    test('Linux prefers CUDA, then Vulkan, then cpuInt8', () {
      final cuda = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(
          platform: StudioPlatform.linux,
          hasCuda: true,
          hasVulkan: true,
        ),
      );
      expect(cuda.selectedBackend, ModelBackend.cuda);

      final vulkan = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(platform: StudioPlatform.linux, hasVulkan: true),
      );
      expect(vulkan.selectedBackend, ModelBackend.vulkan);

      final cpu = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(platform: StudioPlatform.linux),
      );
      expect(cpu.selectedBackend, ModelBackend.cpuInt8);
    });

    test('Android prefers NNAPI and falls back to cpuInt8', () {
      final nnapi = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(hasNnapi: true, availableMemoryMb: 2048),
      );
      expect(nnapi.selectedBackend, ModelBackend.nnapi);
      expect(nnapi.selectedVariant!.qualityTier, ModelQualityTier.tiny);
      expect(nnapi.selectedVariant!.quantization, ModelQuantization.int8);

      final cpu = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(hasNnapi: false, availableMemoryMb: 2048),
      );
      expect(cpu.selectedBackend, ModelBackend.cpuInt8);
    });

    test('Web prefers WebGPU, then WASM', () {
      final gpu = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(hasWebGpu: true, hasWasmSimd: true),
      );
      expect(gpu.selectedBackend, ModelBackend.webGpu);
      expect(gpu.selectedVariant!.qualityTier, ModelQualityTier.tiny);

      final wasm = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(hasWasmSimd: true),
      );
      expect(wasm.selectedBackend, ModelBackend.wasm);
    });
  });

  group('mobile thermal, battery and memory gates', () {
    test('iOS serious thermal state blocks local inference', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          platform: StudioPlatform.ios,
          hasCoreMl: true,
          thermalState: ThermalState.serious,
        ),
        preference: const RoutePreference(allowRemoteOffload: false),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.degradeCode, RouteDegradeCode.thermalThrottled);
      expect(decision.degradeCode.wireCode, 'THERMAL_THROTTLED');
      expect(decision.reasonZh, contains('热状态'));
      expect(decision.reasonEn, contains('thermal'));
    });

    test('Android critical thermal with a desktop peer offloads instead', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          hasNnapi: true,
          thermalState: ThermalState.critical,
          onlinePeers: [desktopPeer(peerId: 'desk-a')],
        ),
      );
      expect(decision.isAvailable, isTrue);
      expect(decision.availability, RouteAvailability.remoteOffload);
      expect(decision.offloadToPeer, isTrue);
      expect(decision.targetPeerId, 'desk-a');
      expect(decision.selectedBackend, ModelBackend.remotePeerOffload);
      expect(decision.peerBackend, ModelBackend.cuda);
      expect(decision.reasonZh, contains('热状态'));
      expect(decision.reasonEn, contains('thermally'));
    });

    test('low battery without charging gates Android local inference', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          hasNnapi: true,
          batteryLevelPercent: 15,
          isCharging: false,
        ),
        preference: const RoutePreference(allowRemoteOffload: false),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.degradeCode.wireCode, 'LOW_BATTERY_GATED');
      expect(decision.reasonZh, contains('电量'));
      expect(decision.reasonEn, contains('battery'));
    });

    test('charging at low battery still allows local Android inference', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          hasNnapi: true,
          batteryLevelPercent: 5,
          isCharging: true,
        ),
      );
      expect(decision.isAvailable, isTrue);
      expect(decision.selectedBackend, ModelBackend.nnapi);
    });

    test('fair thermal still runs locally but prefers a lighter tier', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          platform: StudioPlatform.ios,
          hasCoreMl: true,
          availableMemoryMb: 4096,
          thermalState: ThermalState.fair,
        ),
      );
      expect(decision.isAvailable, isTrue);
      expect(decision.selectedBackend, ModelBackend.coremlMetal);
      expect(decision.selectedVariant!.qualityTier, ModelQualityTier.tiny);
    });

    test('insufficient memory is reported honestly', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: mobile(
          hasNnapi: true,
          availableMemoryMb: 64,
          availableDiskMb: 8192,
        ),
        preference: const RoutePreference(allowRemoteOffload: false),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.degradeCode.wireCode, 'INSUFFICIENT_MEMORY');
      expect(decision.reasonZh, contains('内存'));
      expect(decision.reasonEn, contains('memory'));
    });

    test('insufficient disk is reported honestly', () {
      final decision = router.route(
        task: ModelTaskKind.portraitMatting,
        profile: desktop(
          platform: StudioPlatform.linux,
          hasCuda: true,
          availableMemoryMb: 16384,
          availableDiskMb: 16,
        ),
        preference: const RoutePreference(allowRemoteOffload: false),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.degradeCode.wireCode, 'INSUFFICIENT_DISK');
      expect(decision.reasonZh, contains('磁盘'));
      expect(decision.reasonEn, contains('disk'));
    });
  });

  group('Web offload and honest degrade', () {
    test('offloads to an online desktop peer when WebGPU and WASM are absent', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(
          onlinePeers: [
            desktopPeer(peerId: 'peer-z', availableMemoryMb: 8192),
            desktopPeer(peerId: 'peer-a', availableMemoryMb: 8192),
          ],
        ),
      );
      expect(decision.isAvailable, isTrue);
      expect(decision.offloadToPeer, isTrue);
      expect(decision.selectedBackend, ModelBackend.remotePeerOffload);
      // Equal memory: stable peerId ascending tie-break.
      expect(decision.targetPeerId, 'peer-a');
      expect(decision.reasonZh, contains('卸载'));
      expect(decision.reasonEn, contains('offloading'));
    });

    test('prefers the desktop peer with more memory', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(
          onlinePeers: [
            desktopPeer(peerId: 'small', availableMemoryMb: 4096),
            desktopPeer(peerId: 'large', availableMemoryMb: 32768),
          ],
        ),
      );
      expect(decision.targetPeerId, 'large');
    });

    test('ignores offline, unschedulable, or mobile peers', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(
          onlinePeers: [
            desktopPeer(peerId: 'offline', isOnline: false),
            desktopPeer(peerId: 'busy', isSchedulable: false),
            desktopPeer(
              peerId: 'phone',
              platform: StudioPlatform.android,
            ),
          ],
        ),
        preference: const RoutePreference(allowRemoteOffload: true),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.degradeCode.wireCode, 'NO_ONLINE_DESKTOP_PEER');
    });

    test('honestly degrades when WebGPU, WASM and desktop peers are all missing', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.selectedBackend, isNull);
      expect(decision.selectedVariant, isNull);
      expect(decision.degradeCode.wireCode, 'NO_ONLINE_DESKTOP_PEER');
      expect(
        decision.allCodes.map((code) => code.wireCode),
        containsAll(['NO_ONLINE_DESKTOP_PEER', 'NO_SUPPORTED_BACKEND']),
      );
      expect(decision.reasonZh, contains('绝不虚标硬件'));
      expect(decision.reasonEn, contains('never assumed'));
    });

    test('does not invent a Web cpuInt8 backend', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: webDevice(),
        preference: const RoutePreference(allowRemoteOffload: false),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.selectedBackend, isNot(ModelBackend.cpuInt8));
      expect(decision.degradeCode.wireCode, 'NO_SUPPORTED_BACKEND');
    });
  });

  group('preferences and catalog tasks', () {
    test('honors a requested model id when it fits', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(platform: StudioPlatform.linux, hasCuda: true),
        preference: const RoutePreference(requestedModelId: 'whisper-base-fp16'),
      );
      expect(decision.selectedVariant!.id, 'whisper-base-fp16');
      expect(decision.selectedBackend, ModelBackend.cuda);
    });

    test('unknown requested id is an honest no-match', () {
      final decision = router.route(
        task: ModelTaskKind.asr,
        profile: desktop(),
        preference: const RoutePreference(requestedModelId: 'does-not-exist'),
      );
      expect(decision.isAvailable, isFalse);
      expect(decision.degradeCode.wireCode, 'NO_MATCHING_VARIANT');
    });

    test('routes vision tracking and portrait matting on a capable desktop', () {
      final tracking = router.route(
        task: ModelTaskKind.visionTracking,
        profile: desktop(platform: StudioPlatform.linux, hasCuda: true),
      );
      expect(tracking.selectedVariant!.id, 'sam2.1-hiera-tiny');
      expect(tracking.selectedBackend, ModelBackend.cuda);

      final matting = router.route(
        task: ModelTaskKind.portraitMatting,
        profile: desktop(
          platform: StudioPlatform.windows,
          hasDirectMl: true,
          availableMemoryMb: 8192,
          availableDiskMb: 8192,
        ),
      );
      expect(matting.selectedVariant!.id, 'birefnet-portrait');
      expect(matting.selectedBackend, ModelBackend.directml);
    });
  });
}
