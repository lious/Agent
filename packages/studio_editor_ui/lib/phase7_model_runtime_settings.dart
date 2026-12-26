/// Phase 7 settings card: six-platform model routing + LRU preview.
/// Web-safe with no native platform I/O dependencies.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_model_runtime/studio_model_runtime.dart' as runtime;

import 'studio_platform_ux.dart';
import 'workbench_editing_bay_theme.dart';

/// Maps product UX kind to the 7.03 runtime platform enum.
runtime.StudioPlatform studioPlatformForUx(StudioPlatformUxKind kind) {
  return switch (kind) {
    StudioPlatformUxKind.macOSDesktop => runtime.StudioPlatform.macos,
    StudioPlatformUxKind.windowsDesktop => runtime.StudioPlatform.windows,
    StudioPlatformUxKind.linuxDesktop => runtime.StudioPlatform.linux,
    StudioPlatformUxKind.webDesktop => runtime.StudioPlatform.web,
    StudioPlatformUxKind.mobileCompact => runtime.StudioPlatform.android,
  };
}

runtime.AcceleratorProfile _defaultAccelerators(runtime.StudioPlatform p) {
  return switch (p) {
    runtime.StudioPlatform.macos => const runtime.AcceleratorProfile(
        hasMetal: true,
        hasCoreMl: true,
      ),
    runtime.StudioPlatform.ios => const runtime.AcceleratorProfile(
        hasMetal: true,
        hasCoreMl: true,
      ),
    runtime.StudioPlatform.windows => const runtime.AcceleratorProfile(
        hasDirectMl: true,
      ),
    runtime.StudioPlatform.linux => const runtime.AcceleratorProfile(),
    runtime.StudioPlatform.android => const runtime.AcceleratorProfile(
        hasNnapi: true,
      ),
    runtime.StudioPlatform.web => const runtime.AcceleratorProfile(
        // Demo defaults omit WebGPU/WASM so the settings card can show
        // honest degrade vs remotePeerOffload when a peer is toggled.
        hasWebGpu: false,
        hasWasmSimd: false,
      ),
  };
}

runtime.DeviceRuntimeProfile buildDefaultDeviceProfile(
  runtime.StudioPlatform platform, {
  bool simulateOnlineDesktopPeer = false,
}) {
  final peers = <runtime.OnlinePeerCapability>[
    if (simulateOnlineDesktopPeer)
      const runtime.OnlinePeerCapability(
        peerId: 'peer.linux.demo',
        platform: runtime.StudioPlatform.linux,
        availableMemoryMb: 8192,
        availableDiskMb: 51200,
        supportedTasks: {
          runtime.ModelTaskKind.asr,
          runtime.ModelTaskKind.visionTracking,
        },
        supportedBackends: {runtime.ModelBackend.cpuInt8},
      ),
  ];
  final memory = platform.isMobile
      ? 3072
      : platform.isWeb
          ? 2048
          : 16384;
  final disk = platform.isMobile
      ? 8192
      : platform.isWeb
          ? 512
          : 102400;
  return runtime.DeviceRuntimeProfile(
    platform: platform,
    availableMemoryMb: memory,
    availableDiskMb: disk,
    accelerators: _defaultAccelerators(platform),
    batteryLevelPercent: platform.isMobile ? 80 : null,
    isCharging: false,
    thermalState: runtime.ThermalState.nominal,
    onlinePeers: peers,
  );
}

class Phase7ModelRuntimeSettingsCard extends StatefulWidget {
  const Phase7ModelRuntimeSettingsCard({
    super.key,
    required this.profile,
  });

  final StudioPlatformUxProfile profile;

  @override
  State<Phase7ModelRuntimeSettingsCard> createState() =>
      _Phase7ModelRuntimeSettingsCardState();
}

class _Phase7ModelRuntimeSettingsCardState
    extends State<Phase7ModelRuntimeSettingsCard> {
  bool _simulatePeer = false;
  bool _handoffSimulatePeer = false;
  String? _handoffNote;
  late final runtime.PlatformModelRouter _router =
      runtime.PlatformModelRouter();
  late final runtime.ModelCatalog _catalog = runtime.ModelCatalog.official();

  Widget _buildSectionCard({
    required Key key,
    required String heading,
    required List<Widget> children,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        key: key,
        color: const Color(EditingBayTokens.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: const BorderSide(
            color: Color(EditingBayTokens.hairline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(EditingBayTokens.textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          ...children,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = studioPlatformForUx(widget.profile.kind);
    final device = buildDefaultDeviceProfile(
      platform,
      simulateOnlineDesktopPeer: _simulatePeer,
    );
    final pref = runtime.RoutePreference(allowRemoteOffload: true);
    final asr = _router.route(
      task: runtime.ModelTaskKind.asr,
      profile: device,
      preference: pref,
    );
    final vision = _router.route(
      task: runtime.ModelTaskKind.visionTracking,
      profile: device,
      preference: pref,
    );

    // Demo LRU: pretend tiny.en int8 is installed and a larger variant arrives.
    final installed = <runtime.InstalledModelEntry>[
      runtime.InstalledModelEntry(
        modelId: 'whisper-tiny.en-int8',
        sizeBytes: 43550795,
        lastUsedAt: DateTime.utc(2026, 11, 1),
      ),
      runtime.InstalledModelEntry(
        modelId: 'sam2.1-hiera-tiny',
        sizeBytes: 156008466,
        lastUsedAt: DateTime.utc(2026, 10, 1),
        pinned: true,
      ),
    ];
    final incoming = _catalog.byId('whisper-small-int8') ??
        _catalog.byTask(runtime.ModelTaskKind.asr).last;
    final eviction = const runtime.ModelCacheEvictionPlanner().plan(
      maxBudgetBytes: 200 * 1024 * 1024,
      installed: installed,
      incomingSizeBytes: incoming.sizeBytes,
      incomingModelId: incoming.id,
    );

    String summarize(runtime.ModelRouteDecision d) {
      final backend = d.selectedBackend?.name ?? 'none';
      final variant = d.selectedVariant?.id ?? '-';
      final offload = d.offloadToPeer
          ? ' · peer=${d.targetPeerId} (${d.peerBackend?.name})'
          : '';
      return '${d.availability.name} · $backend · $variant$offload\n${d.reasonZh}';
    }

    const bodyStyle = TextStyle(
      fontSize: 12,
      color: Color(EditingBayTokens.textSecondary),
    );
    const labelStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: Color(EditingBayTokens.textPrimary),
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Material(
        key: const Key('p7-model-runtime-settings'),
        color: const Color(EditingBayTokens.surface),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: const BorderSide(
            color: Color(EditingBayTokens.hairline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '本地模型与跨端算力路由',
                key: Key('p7-model-runtime-title'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayTokens.textPrimary),
                ),
              ),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: const Key('p7-model-runtime-honesty-badge'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.statusInfo),
                    ),
                  ),
                  child: const Text(
                    '说明：此处展示 7.03/8.03/9.04 决策与调度契约；不下载权重，不声称真机 CoreML/DirectML/NNAPI 或多设备网络传输已验证。',
                    style: bodyStyle,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildSectionCard(
                key: const Key('p7-model-runtime-platform-card'),
                heading: '运行平台与同伴模拟',
                children: [
                  Text(
                    key: const Key('p7-model-runtime-platform'),
                    '当前平台：${platform.name}（由 UX ${widget.profile.kind.name} 映射；真机后端尚未实机验证）',
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: SwitchListTile(
                      key: const Key('p7-model-runtime-simulate-peer'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        '模拟在线桌面同伴（remotePeerOffload）',
                        style: labelStyle,
                      ),
                      subtitle: const Text(
                        'Web 或资源不足时可查看跨端卸载路由；关闭后展示无同伴诚实降级。',
                        style: bodyStyle,
                      ),
                      activeThumbColor: const Color(EditingBayTokens.accent),
                      value: _simulatePeer,
                      onChanged: (v) => setState(() => _simulatePeer = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildSectionCard(
                key: const Key('p7-model-runtime-routing-card'),
                heading: '算力路由推荐（ASR / 视觉追踪）',
                children: [
                  const Text('ASR 推荐路由', style: labelStyle),
                  const SizedBox(height: 4),
                  Text(
                    key: const Key('p7-model-runtime-asr'),
                    summarize(asr),
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 8),
                  const Text('视觉追踪推荐路由', style: labelStyle),
                  const SizedBox(height: 4),
                  Text(
                    key: const Key('p7-model-runtime-vision'),
                    summarize(vision),
                    style: bodyStyle,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildSectionCard(
                key: const Key('p7-model-runtime-cache-card'),
                heading: '缓存预算 LRU、下载规划与租约（8.03）',
                children: [
                  const Text('磁盘预算 LRU 淘汰预览', style: labelStyle),
                  const SizedBox(height: 4),
                  Text(
                    key: const Key('p7-model-runtime-lru'),
                    'incoming=${incoming.id} (${incoming.sizeBytes}B) · '
                    'canProceed=${eviction.canProceed} · code=${eviction.code.wireCode}\n'
                    'evict=${eviction.evictModelIds.join(",")} · '
                    'freed=${eviction.freedBytes} · shortfall=${eviction.shortfallBytes}\n'
                    '${eviction.reasonZh}',
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 8),
                  const Text('断点校验下载规划（8.03）', style: labelStyle),
                  const SizedBox(height: 4),
                  Builder(
                    builder: (context) {
                      final plan = const runtime.ModelDownloadPlanner().plan(
                        variant: incoming,
                        maxBudgetBytes: 200 * 1024 * 1024,
                        installed: installed,
                      );
                      return Text(
                        key: const Key('p8-model-download-plan'),
                        'canProceed=${plan.canProceed} · chunks=${plan.chunks.length} · '
                        'remainingBytes=${plan.remainingBytes} · '
                        'shortfall=${plan.shortfallBytes}\n${plan.reasonZh}',
                        style: bodyStyle,
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text('同会话跨端卸载租约（8.03）', style: labelStyle),
                  const SizedBox(height: 4),
                  Builder(
                    builder: (context) {
                      final now = DateTime.utc(2026, 12, 3, 9, 0, 0);
                      final coordinator =
                          runtime.RemoteOffloadSessionCoordinator();
                      if (_simulatePeer) {
                        coordinator.registerPeer(
                          capability: const runtime.OnlinePeerCapability(
                            peerId: 'peer.linux.demo',
                            platform: runtime.StudioPlatform.linux,
                            availableMemoryMb: 8192,
                            availableDiskMb: 51200,
                            supportedTasks: {
                              runtime.ModelTaskKind.asr,
                              runtime.ModelTaskKind.visionTracking,
                            },
                            supportedBackends: {runtime.ModelBackend.cpuInt8},
                          ),
                          now: now,
                        );
                      }
                      final peers = coordinator.peers(now: now);
                      final summary = peers.isEmpty
                          ? '无在线桌面同伴；本地不可用时将诚实降级（真机网络传输未验证）。'
                          : 'peers=${peers.map((p) => "${p.peerId}:${p.alive ? "alive" : "stale"}").join(",")} · '
                              'lease 心跳协议已就绪（真机传输未验证）。';
                      return Text(
                        key: const Key('p8-model-offload-lease'),
                        summary,
                        style: bodyStyle,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildSectionCard(
                key: const Key('p7-model-runtime-handoff-card'),
                heading: '跨端断点接力状态（9.04）',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        key: const Key('p9-handoff-simulate-peer'),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        backgroundColor: const Color(EditingBayTokens.surface),
                        selectedColor: const Color(EditingBayTokens.accent),
                        checkmarkColor: const Color(EditingBayTokens.onAccent),
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
                        ),
                        label: Text(
                          _handoffSimulatePeer ? '模拟在线同伴：开' : '模拟在线同伴：关',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(
                              _handoffSimulatePeer
                                  ? EditingBayTokens.onAccent
                                  : EditingBayTokens.textPrimary,
                            ),
                          ),
                        ),
                        selected: _handoffSimulatePeer,
                        onSelected: (v) {
                          setState(() {
                            _handoffSimulatePeer = v;
                            _handoffNote = _demoHandoffNote(simulatePeer: v);
                          });
                        },
                      ),
                      OutlinedButton(
                        key: const Key('p9-handoff-refresh'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          foregroundColor: const Color(
                            EditingBayTokens.textPrimary,
                          ),
                          side: const BorderSide(
                            color: Color(EditingBayTokens.hairline),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _handoffNote = _demoHandoffNote(
                              simulatePeer: _handoffSimulatePeer,
                            );
                          });
                        },
                        child: const Text('刷新断点接力状态'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    key: const Key('p9-handoff-status'),
                    _handoffNote ??
                        '尚未刷新。无在线同伴时进入 handoffPending / NO_ELIGIBLE_PEER 并保留检查点。',
                    style: bodyStyle,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _demoHandoffNote({required bool simulatePeer}) {
    final now = DateTime.utc(2026, 12, 3, 10, 0, 0);
    final coordinator = runtime.CrossDeviceHandoffCoordinator(
      defaultLeaseTtlMs: 60 * 1000,
    );
    if (simulatePeer) {
      coordinator.registerPeer(
        capability: const runtime.HandoffPeerCapability(
          peerId: 'peer.linux.demo',
          platform: runtime.StudioPlatform.linux,
          availableMemoryMb: 8192,
          supportedJobs: {
            runtime.HandoffJobKind.asr,
            runtime.HandoffJobKind.renderExport,
            runtime.HandoffJobKind.translation,
          },
        ),
        now: now,
      );
    }
    final started = coordinator.startJob(
      jobId: 'workbench-demo-render',
      sessionId: 'session-demo',
      jobKind: runtime.HandoffJobKind.renderExport,
      totalStages: 1,
      chunks: [
        runtime.HandoffChunkSnapshot(chunkId: 'chunk-0', index: 0, stage: 1),
      ],
      now: now,
    );
    final job = started.job;
    final pending = job?.status == runtime.HandoffJobStatus.handoffPending;
    return '跨端断点接力：status=${job?.status.name ?? "none"} · '
        'owner=${job?.ownerPeerId ?? "-"} · '
        'progress=${((job?.progress ?? 0) * 100).round()}% · '
        'code=${started.code.wireCode} · '
        '${pending ? "诚实挂起并保留检查点" : "已分配/可接管"} · ${started.reasonZh}';
  }
}
