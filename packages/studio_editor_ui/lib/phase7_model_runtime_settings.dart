/// Phase 7 settings card: six-platform model routing + LRU preview.
/// Web-safe with no native platform I/O dependencies.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_model_runtime/studio_model_runtime.dart' as runtime;

import 'inspector_3d_runtime_transitions_4panels_i18n.dart';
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
  bool _handoffRefreshed = false;
  late final runtime.PlatformModelRouter _router =
      runtime.PlatformModelRouter();
  late final runtime.ModelCatalog _catalog = runtime.ModelCatalog.official();

  Widget _buildSectionCard({
    required EditingBayPalette palette,
    required Key key,
    required String heading,
    required List<Widget> children,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        key: key,
        color: Color(palette.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(
            color: Color(palette.hairline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(palette.textPrimary),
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
    final palette = EditingBayPalette.of(context);
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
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
      final note = i18n.p7RouteNote(d.availability.name, d.reasonZh);
      return '${d.availability.name} · $backend · $variant$offload\n$note';
    }

    final bodyStyle = TextStyle(
      fontSize: 12,
      color: Color(palette.textSecondary),
    );
    final labelStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: Color(palette.textPrimary),
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Material(
        key: const Key('p7-model-runtime-settings'),
        color: Color(palette.surface),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(
            color: Color(palette.hairline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    i18n.p7Title,
                    key: const Key('p7-model-runtime-title'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(palette.textPrimary),
                    ),
                  ),
                  Directionality(
                    key: const Key('c49-model-runtime-technical-ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '7.03 / 8.03 / 9.04',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(palette.textSecondary),
                      ),
                    ),
                  ),
                ],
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
                    color: Color(palette.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(palette.statusInfo),
                    ),
                  ),
                  child: Text(
                    i18n.p7HonestyBadge,
                    style: bodyStyle,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildSectionCard(
                  palette: palette,
                key: const Key('p7-model-runtime-platform-card'),
                heading: i18n.p7PlatformHeading,
                children: [
                  Text(
                    key: const Key('p7-model-runtime-platform'),
                    i18n.p7CurrentPlatform(platform.name, widget.profile.kind.name),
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
                      title: Text(
                        i18n.p7SimulatePeerTitle,
                        style: labelStyle,
                      ),
                      subtitle: Text(
                        i18n.p7SimulatePeerSubtitle,
                        style: bodyStyle,
                      ),
                      activeThumbColor: Color(palette.accent),
                      value: _simulatePeer,
                      onChanged: (v) => setState(() => _simulatePeer = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildSectionCard(
                  palette: palette,
                key: const Key('p7-model-runtime-routing-card'),
                heading: i18n.p7RoutingHeading,
                children: [
                  Text(i18n.p7AsrRouteLabel, style: labelStyle),
                  const SizedBox(height: 4),
                  Text(
                    key: const Key('p7-model-runtime-asr'),
                    summarize(asr),
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 8),
                  Text(i18n.p7VisionRouteLabel, style: labelStyle),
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
                  palette: palette,
                key: const Key('p7-model-runtime-cache-card'),
                heading: i18n.p7CacheHeading,
                children: [
                  Text(i18n.p7LruPreviewLabel, style: labelStyle),
                  const SizedBox(height: 4),
                  Text(
                    key: const Key('p7-model-runtime-lru'),
                    'incoming=${incoming.id} (${incoming.sizeBytes}B) · '
                    'canProceed=${eviction.canProceed} · code=${eviction.code.wireCode}\n'
                    'evict=${eviction.evictModelIds.join(",")} · '
                    'freed=${eviction.freedBytes} · shortfall=${eviction.shortfallBytes}\n'
                    '${i18n.p7EvictionNote(eviction.canProceed, eviction.code.wireCode, eviction.reasonZh)}',
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 8),
                  Text(i18n.p7DownloadPlanLabel, style: labelStyle),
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
                        'shortfall=${plan.shortfallBytes}\n'
                        '${i18n.p7DownloadNote(plan.canProceed, plan.chunks.length, plan.reasonZh)}',
                        style: bodyStyle,
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(i18n.p7OffloadLeaseLabel, style: labelStyle),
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
                          ? i18n.p7NoPeersSummary
                          : i18n.p7PeersReadySummary(
                              peers
                                  .map(
                                    (p) =>
                                        '${p.peerId}:${p.alive ? "alive" : "stale"}',
                                  )
                                  .join(','),
                            );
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
                  palette: palette,
                key: const Key('p7-model-runtime-handoff-card'),
                heading: i18n.p7HandoffHeading,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        key: const Key('p9-handoff-simulate-peer'),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        backgroundColor: Color(palette.surface),
                        selectedColor: Color(palette.accent),
                        checkmarkColor: Color(palette.onAccent),
                        side: BorderSide(
                          color: Color(palette.hairline),
                        ),
                        label: Text(
                          i18n.p7HandoffSimChip(_handoffSimulatePeer),
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(
                              _handoffSimulatePeer
                                  ? palette.onAccent
                                  : palette.textPrimary,
                            ),
                          ),
                        ),
                        selected: _handoffSimulatePeer,
                        onSelected: (v) {
                          setState(() {
                            _handoffSimulatePeer = v;
                            _handoffRefreshed = true;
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
                          foregroundColor: Color(
                            palette.textPrimary,
                          ),
                          side: BorderSide(
                            color: Color(palette.hairline),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _handoffRefreshed = true;
                          });
                        },
                        child: Text(i18n.p7HandoffRefreshButton),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    key: const Key('p9-handoff-status'),
                    _handoffRefreshed
                        ? _demoHandoffNote(
                            i18n: i18n,
                            simulatePeer: _handoffSimulatePeer,
                          )
                        : i18n.p7HandoffNotRefreshed,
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

  String _demoHandoffNote({
    required Inspector3dRuntimeTransitions4PanelsI18n i18n,
    required bool simulatePeer,
  }) {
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
    return i18n.p7HandoffSummary(
      statusName: job?.status.name ?? 'none',
      ownerPeerId: job?.ownerPeerId ?? '-',
      progressPct: ((job?.progress ?? 0) * 100).round(),
      wireCode: started.code.wireCode,
      pending: pending,
      reasonZh: started.reasonZh,
    );
  }
}
