/// Deterministic six-platform model runtime router.
/// Web-safe: this library does not import the dart IO library.
library;

import 'device_profile.dart';
import 'enums.dart';
import 'model_catalog.dart';
import 'model_variant.dart';
import 'route_decision.dart';

final class _ScoredCandidate {
  const _ScoredCandidate({
    required this.variant,
    required this.backend,
    required this.score,
  });

  final ModelVariantSpec variant;
  final ModelBackend backend;
  final int score;
}

final class _PeerCandidate {
  const _PeerCandidate({
    required this.peer,
    required this.backend,
    required this.variant,
    required this.score,
  });

  final OnlinePeerCapability peer;
  final ModelBackend backend;
  final ModelVariantSpec variant;
  final int score;
}

/// Six-platform runtime router with honest degrade reasons.
///
/// Hardware support is never implied: a backend is selected only when
/// the corresponding accelerator flag is present (or the backend is
/// software `cpuInt8` on a native platform) and a catalog variant
/// lists that backend and platform.
final class PlatformModelRouter {
  PlatformModelRouter({ModelCatalog? catalog})
      : catalog = catalog ?? ModelCatalog.official();

  final ModelCatalog catalog;

  /// Route [task] for [profile] under optional [preference].
  ModelRouteDecision route({
    required ModelTaskKind task,
    required DeviceRuntimeProfile profile,
    RoutePreference preference = const RoutePreference(),
  }) {
    var candidates = catalog.byTask(task);
    if (preference.requestedModelId != null) {
      candidates = [
        for (final variant in candidates)
          if (variant.id == preference.requestedModelId) variant,
      ];
    }
    if (candidates.isEmpty) {
      final id = preference.requestedModelId;
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.noMatchingVariant,
        reasonZh: id == null
            ? '目录中没有可用于该任务的模型变体。'
            : '目录中没有任务匹配且 ID 为「$id」的模型变体。',
        reasonEn: id == null
            ? 'No catalog variant is available for this task.'
            : 'No catalog variant with id "$id" is available for this task.',
      );
    }

    final thermalGated = profile.isThermalGated;
    final batteryGated = profile.isLowBatteryGated;
    final localBlocked = thermalGated || batteryGated;

    if (!localBlocked) {
      final local = _bestLocal(candidates, profile, preference);
      if (local != null) {
        return ModelRouteDecision.local(
          backend: local.backend,
          variant: local.variant,
          reasonZh:
              '已在${_platformZh(profile.platform)}选择${_backendZh(local.backend)}'
              '后端与模型「${local.variant.displayName}」。',
          reasonEn:
              'Selected ${_backendEn(local.backend)} on '
              '${_platformEn(profile.platform)} with '
              '${local.variant.displayName}.',
        );
      }
    }

    if (preference.allowRemoteOffload) {
      final remote = _bestPeer(candidates, profile, preference);
      if (remote != null) {
        final cause = thermalGated
            ? '本机处于严重或致命热状态，已改为'
            : batteryGated
                ? '本机电量过低且未充电，已改为'
                : '本机没有可用的本地后端或资源不足，已改为';
        final causeEn = thermalGated
            ? 'Local device is thermally throttled; '
            : batteryGated
                ? 'Local battery is too low and not charging; '
                : 'No usable local backend or resources; ';
        return ModelRouteDecision.offload(
          variant: remote.variant,
          targetPeerId: remote.peer.peerId,
          peerBackend: remote.backend,
          reasonZh:
              '$cause向在线桌面端「${remote.peer.peerId}」卸载，'
              '同伴将使用${_backendZh(remote.backend)}运行'
              '「${remote.variant.displayName}」。',
          reasonEn:
              '${causeEn}offloading to online desktop peer '
              '"${remote.peer.peerId}", which will run '
              '${remote.variant.displayName} with '
              '${_backendEn(remote.backend)}.',
        );
      }
    }

    return _unavailable(
      candidates: candidates,
      profile: profile,
      preference: preference,
      thermalGated: thermalGated,
      batteryGated: batteryGated,
    );
  }

  _ScoredCandidate? _bestLocal(
    List<ModelVariantSpec> variants,
    DeviceRuntimeProfile profile,
    RoutePreference preference,
  ) {
    final backends = localBackendPriority(profile);
    _ScoredCandidate? best;
    for (final backend in backends) {
      for (final variant in variants) {
        if (!_fitsLocal(variant, backend, profile)) continue;
        final score = _score(variant, backend, profile, preference);
        final candidate = _ScoredCandidate(
          variant: variant,
          backend: backend,
          score: score,
        );
        if (_isBetter(candidate, best)) {
          best = candidate;
        }
      }
      // First listed backend that has any fitting variant wins;
      // scoring only ranks variants inside that backend.
      if (best != null) return best;
    }
    return null;
  }

  _PeerCandidate? _bestPeer(
    List<ModelVariantSpec> variants,
    DeviceRuntimeProfile profile,
    RoutePreference preference,
  ) {
    _PeerCandidate? best;
    for (final peer in profile.onlinePeers) {
      if (!peer.canAcceptOffload || !peer.supportsTask(variants.first.taskKind)) {
        continue;
      }
      final peerProfile = DeviceRuntimeProfile(
        platform: peer.platform,
        availableMemoryMb: peer.availableMemoryMb,
        availableDiskMb: peer.availableDiskMb,
        accelerators: _acceleratorsFromBackends(peer.supportedBackends),
        thermalState: ThermalState.nominal,
        isCharging: true,
      );
      final local = _bestLocal(variants, peerProfile, preference);
      if (local == null) continue;
      if (peer.supportedBackends.isNotEmpty &&
          !peer.supportedBackends.contains(local.backend) &&
          local.backend != ModelBackend.cpuInt8) {
        // If the peer advertised a backend set, require the selected
        // accelerator to be in that set. cpuInt8 is always implied for
        // a desktop peer unless the set is non-empty and excludes it.
        continue;
      }
      if (peer.supportedBackends.isNotEmpty &&
          local.backend == ModelBackend.cpuInt8 &&
          !peer.supportedBackends.contains(ModelBackend.cpuInt8)) {
        continue;
      }
      final candidate = _PeerCandidate(
        peer: peer,
        backend: local.backend,
        variant: local.variant,
        score: local.score,
      );
      if (_isBetterPeer(candidate, best)) {
        best = candidate;
      }
    }
    return best;
  }

  ModelRouteDecision _unavailable({
    required List<ModelVariantSpec> candidates,
    required DeviceRuntimeProfile profile,
    required RoutePreference preference,
    required bool thermalGated,
    required bool batteryGated,
  }) {
    final additional = <RouteDegradeCode>[];
    if (thermalGated) {
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.thermalThrottled,
        additionalCodes: preference.allowRemoteOffload
            ? const [RouteDegradeCode.noOnlineDesktopPeer]
            : const [],
        reasonZh: preference.allowRemoteOffload
            ? '本机处于严重或致命热状态，禁止本地推理，且没有可调度的在线桌面同伴，因此不可用。'
            : '本机处于严重或致命热状态，禁止本地推理，因此不可用。',
        reasonEn: preference.allowRemoteOffload
            ? 'Local inference is blocked by a serious or critical thermal '
                'state, and no schedulable online desktop peer is available.'
            : 'Local inference is blocked by a serious or critical thermal state.',
      );
    }
    if (batteryGated) {
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.lowBatteryGated,
        additionalCodes: preference.allowRemoteOffload
            ? const [RouteDegradeCode.noOnlineDesktopPeer]
            : const [],
        reasonZh: preference.allowRemoteOffload
            ? '本机电量不高于 $lowBatteryThresholdPercent% 且未充电，禁止本地推理，且没有可调度的在线桌面同伴，因此不可用。'
            : '本机电量不高于 $lowBatteryThresholdPercent% 且未充电，禁止本地推理，因此不可用。',
        reasonEn: preference.allowRemoteOffload
            ? 'Local inference is blocked because battery is at or below '
                '$lowBatteryThresholdPercent% and the device is not charging, '
                'and no schedulable online desktop peer is available.'
            : 'Local inference is blocked because battery is at or below '
                '$lowBatteryThresholdPercent% and the device is not charging.',
      );
    }

    final backends = localBackendPriority(profile);
    final memoryShortfall = _minMemoryShortfall(candidates, profile);
    final diskShortfall = _minDiskShortfall(candidates, profile);
    final anyPlatformMatch =
        candidates.any((variant) => variant.supportsPlatform(profile.platform));
    final anyBackendMatch = candidates.any(
      (variant) => backends.any(variant.supportsBackend),
    );

    if (backends.isEmpty || !anyBackendMatch || !anyPlatformMatch) {
      if (preference.allowRemoteOffload) {
        additional.add(RouteDegradeCode.noSupportedBackend);
        return ModelRouteDecision.unavailable(
          code: RouteDegradeCode.noOnlineDesktopPeer,
          additionalCodes: additional,
          reasonZh:
              '本机没有可用的受支持后端（绝不虚标硬件），且同会话中没有可调度的在线桌面同伴，因此不可用。',
          reasonEn:
              'No supported local backend is available (hardware support is '
              'never assumed), and no schedulable online desktop peer is '
              'available in this session.',
        );
      }
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.noSupportedBackend,
        reasonZh: '本机没有可用的受支持后端，且未允许跨端卸载，因此不可用。绝不虚标硬件支持。',
        reasonEn:
            'No supported local backend is available, and remote offload is '
            'not allowed. Hardware support is never assumed.',
      );
    }

    if (memoryShortfall > 0 &&
        (diskShortfall <= 0 || memoryShortfall >= diskShortfall)) {
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.insufficientMemory,
        additionalCodes: preference.allowRemoteOffload
            ? const [RouteDegradeCode.noOnlineDesktopPeer]
            : const [],
        reasonZh:
            '可用内存 ${profile.availableMemoryMb} MB 不足以运行该任务的任何候选模型'
            '（至少还差 $memoryShortfall MB）。',
        reasonEn:
            'Available memory ${profile.availableMemoryMb} MB is insufficient '
            'for any candidate of this task (short by at least '
            '$memoryShortfall MB).',
      );
    }
    if (diskShortfall > 0) {
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.insufficientDisk,
        additionalCodes: preference.allowRemoteOffload
            ? const [RouteDegradeCode.noOnlineDesktopPeer]
            : const [],
        reasonZh:
            '可用磁盘 ${profile.availableDiskMb} MB 不足以容纳该任务的任何候选模型'
            '（至少还差 $diskShortfall MB）。',
        reasonEn:
            'Available disk ${profile.availableDiskMb} MB is insufficient '
            'for any candidate of this task (short by at least '
            '$diskShortfall MB).',
      );
    }

    if (preference.allowRemoteOffload) {
      return ModelRouteDecision.unavailable(
        code: RouteDegradeCode.noOnlineDesktopPeer,
        additionalCodes: [RouteDegradeCode.noSupportedBackend],
        reasonZh: '本机无法路由到可用模型，且没有可调度的在线桌面同伴，因此不可用。',
        reasonEn:
            'No usable local route was found, and no schedulable online '
            'desktop peer is available.',
      );
    }
    return ModelRouteDecision.unavailable(
      code: RouteDegradeCode.noSupportedBackend,
      reasonZh: '本机无法路由到可用模型，因此不可用。',
      reasonEn: 'No usable local route was found.',
    );
  }
}

/// Preferred local backends for [profile], highest priority first.
///
/// Backends whose required hardware flag is absent are omitted.
/// `cpuInt8` is a software fallback on native platforms only — never
/// on Web, where claiming a CPU integer runtime would overstate support.
List<ModelBackend> localBackendPriority(DeviceRuntimeProfile profile) {
  final acc = profile.accelerators;
  switch (profile.platform) {
    case StudioPlatform.macos:
      return [
        if (acc.supportsCoreMlMetal) ModelBackend.coremlMetal,
        if (acc.hasCuda) ModelBackend.cuda,
        if (acc.hasVulkan) ModelBackend.vulkan,
        ModelBackend.cpuInt8,
      ];
    case StudioPlatform.ios:
      return [
        if (acc.supportsCoreMlMetal) ModelBackend.coremlMetal,
        ModelBackend.cpuInt8,
      ];
    case StudioPlatform.windows:
      return [
        if (acc.hasDirectMl) ModelBackend.directml,
        if (acc.hasCuda) ModelBackend.cuda,
        if (acc.hasVulkan) ModelBackend.vulkan,
        ModelBackend.cpuInt8,
      ];
    case StudioPlatform.linux:
      return [
        if (acc.hasCuda) ModelBackend.cuda,
        if (acc.hasVulkan) ModelBackend.vulkan,
        ModelBackend.cpuInt8,
      ];
    case StudioPlatform.android:
      return [
        if (acc.hasNnapi) ModelBackend.nnapi,
        ModelBackend.cpuInt8,
      ];
    case StudioPlatform.web:
      return [
        if (acc.hasWebGpu) ModelBackend.webGpu,
        if (acc.hasWasmSimd) ModelBackend.wasm,
      ];
  }
}

bool _fitsLocal(
  ModelVariantSpec variant,
  ModelBackend backend,
  DeviceRuntimeProfile profile,
) {
  if (!variant.supportsPlatform(profile.platform)) return false;
  if (!variant.supportsBackend(backend)) return false;
  if (profile.availableMemoryMb < variant.minMemoryMb) return false;
  if (profile.availableDiskMb < variant.minDiskMb) return false;
  return true;
}

int _score(
  ModelVariantSpec variant,
  ModelBackend backend,
  DeviceRuntimeProfile profile,
  RoutePreference preference,
) {
  final preferLight = profile.preferLighterVariant ||
      backend == ModelBackend.cpuInt8 ||
      backend == ModelBackend.wasm;
  var score = 0;
  if (preference.preferredTier != null) {
    if (variant.qualityTier == preference.preferredTier) {
      score += 100000;
    } else {
      final delta =
          (variant.qualityTier.rank - preference.preferredTier!.rank).abs();
      score += 10000 - delta * 1000;
    }
  }
  if (preference.preferredQuantization != null) {
    if (variant.quantization == preference.preferredQuantization) {
      score += 5000;
    }
  }
  if (preferLight) {
    score += (4 - variant.qualityTier.rank) * 100;
    score += (2 - variant.quantization.precisionRank) * 10;
    score -= variant.sizeBytes ~/ (1024 * 1024);
  } else {
    score += variant.qualityTier.rank * 100;
    score += variant.quantization.precisionRank * 10;
  }
  return score;
}

bool _isBetter(_ScoredCandidate candidate, _ScoredCandidate? current) {
  if (current == null) return true;
  if (candidate.score != current.score) {
    return candidate.score > current.score;
  }
  return candidate.variant.id.compareTo(current.variant.id) < 0;
}

bool _isBetterPeer(_PeerCandidate candidate, _PeerCandidate? current) {
  if (current == null) return true;
  if (candidate.peer.availableMemoryMb != current.peer.availableMemoryMb) {
    return candidate.peer.availableMemoryMb > current.peer.availableMemoryMb;
  }
  if (candidate.peer.availableDiskMb != current.peer.availableDiskMb) {
    return candidate.peer.availableDiskMb > current.peer.availableDiskMb;
  }
  final byId = candidate.peer.peerId.compareTo(current.peer.peerId);
  if (byId != 0) return byId < 0;
  if (candidate.score != current.score) {
    return candidate.score > current.score;
  }
  return candidate.variant.id.compareTo(current.variant.id) < 0;
}

int _minMemoryShortfall(
  List<ModelVariantSpec> variants,
  DeviceRuntimeProfile profile,
) {
  var best = -1;
  for (final variant in variants) {
    if (!variant.supportsPlatform(profile.platform)) continue;
    final need = variant.minMemoryMb - profile.availableMemoryMb;
    if (need <= 0) return 0;
    if (best < 0 || need < best) best = need;
  }
  return best < 0 ? 0 : best;
}

int _minDiskShortfall(
  List<ModelVariantSpec> variants,
  DeviceRuntimeProfile profile,
) {
  var best = -1;
  for (final variant in variants) {
    if (!variant.supportsPlatform(profile.platform)) continue;
    final need = variant.minDiskMb - profile.availableDiskMb;
    if (need <= 0) return 0;
    if (best < 0 || need < best) best = need;
  }
  return best < 0 ? 0 : best;
}

AcceleratorProfile _acceleratorsFromBackends(Set<ModelBackend> backends) {
  if (backends.isEmpty) {
    // An unspecified peer backend set means "use default desktop
    // software fallback only"; callers that have CUDA/DirectML/etc.
    // must declare them.
    return const AcceleratorProfile();
  }
  return AcceleratorProfile(
    hasCoreMl: backends.contains(ModelBackend.coremlMetal),
    hasMetal: backends.contains(ModelBackend.coremlMetal),
    hasDirectMl: backends.contains(ModelBackend.directml),
    hasCuda: backends.contains(ModelBackend.cuda),
    hasVulkan: backends.contains(ModelBackend.vulkan),
    hasNnapi: backends.contains(ModelBackend.nnapi),
    hasWebGpu: backends.contains(ModelBackend.webGpu),
    hasWasmSimd: backends.contains(ModelBackend.wasm),
  );
}

String _platformZh(StudioPlatform platform) => switch (platform) {
      StudioPlatform.macos => 'macOS',
      StudioPlatform.windows => 'Windows',
      StudioPlatform.linux => 'Linux',
      StudioPlatform.ios => 'iOS',
      StudioPlatform.android => 'Android',
      StudioPlatform.web => 'Web',
    };

String _platformEn(StudioPlatform platform) => _platformZh(platform);

String _backendZh(ModelBackend backend) => switch (backend) {
      ModelBackend.coremlMetal => 'Core ML/Metal',
      ModelBackend.directml => 'DirectML',
      ModelBackend.cuda => 'CUDA',
      ModelBackend.vulkan => 'Vulkan',
      ModelBackend.nnapi => 'NNAPI',
      ModelBackend.cpuInt8 => 'CPU int8',
      ModelBackend.webGpu => 'WebGPU',
      ModelBackend.wasm => 'WASM',
      ModelBackend.remotePeerOffload => '跨端卸载',
    };

String _backendEn(ModelBackend backend) => switch (backend) {
      ModelBackend.coremlMetal => 'Core ML/Metal',
      ModelBackend.directml => 'DirectML',
      ModelBackend.cuda => 'CUDA',
      ModelBackend.vulkan => 'Vulkan',
      ModelBackend.nnapi => 'NNAPI',
      ModelBackend.cpuInt8 => 'CPU int8',
      ModelBackend.webGpu => 'WebGPU',
      ModelBackend.wasm => 'WASM',
      ModelBackend.remotePeerOffload => 'remote peer offload',
    };
