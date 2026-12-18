import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_multi_workload_scheduler_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _peer(
  String peerId, {
  bool online = true,
  bool acceptsRemoteJobs = true,
  bool gplBlocked = false,
  bool hasLgplHardwareLane = true,
  bool hasLgplCpuLane = true,
  int activeJobs = 0,
  int maxConcurrentJobs = 2,
}) {
  return ComputePeerCapabilityProfile(
    peerId: peerId,
    online: online,
    acceptsRemoteJobs: acceptsRemoteJobs,
    hasLgplHardwareLane: hasLgplHardwareLane,
    hasLgplCpuLane: hasLgplCpuLane,
    gplBlocked: gplBlocked,
    activeJobs: activeJobs,
    maxConcurrentJobs: maxConcurrentJobs,
  );
}

List<ComputePeerCapabilityProfile> _buildPeers() {
  return <ComputePeerCapabilityProfile>[
    _peer('peer-gpu-1', maxConcurrentJobs: 2),
    _peer('peer-gpu-2', maxConcurrentJobs: 1),
  ];
}

List<ComputePrioritizedWorkloadSpec> _buildWorkloads() {
  return const <ComputePrioritizedWorkloadSpec>[
    ComputePrioritizedWorkloadSpec(
      priority: ComputeWorkloadPriority.background,
      submissionOrder: 0,
      request: ComputeWorkloadPartitionRequest(
        workloadId: 'wl-bg-01',
        kind: ComputeWorkloadKind.audioWaveform,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 1000000,
      ),
    ),
    ComputePrioritizedWorkloadSpec(
      priority: ComputeWorkloadPriority.critical,
      submissionOrder: 2,
      request: ComputeWorkloadPartitionRequest(
        workloadId: 'wl-crit-01',
        kind: ComputeWorkloadKind.proxyTranscode,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 1000000,
      ),
    ),
    ComputePrioritizedWorkloadSpec(
      priority: ComputeWorkloadPriority.high,
      submissionOrder: 1,
      request: ComputeWorkloadPartitionRequest(
        workloadId: 'wl-high-01',
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 1000000,
      ),
    ),
  ];
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 960, child: child),
      ),
    ),
  );
}

void main() {
  group('CrossDeviceMultiWorkloadSchedulerStrip (P0 UI Batch 18 TDD)', () {
    testWidgets(
      'T1: renders summary, 4 global counts, peerSlotUsage, 64-hex scheduleSha256, ranked workload cards, worker honesty & 3 badges',
      (WidgetTester tester) async {
        final peers = _buildPeers();
        final workloads = _buildWorkloads();
        final expected = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-multi-01',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          workloads: workloads,
        );
        expect(expected.totalRemoteChunkCount, greaterThan(0));

        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-multi-01',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: peers,
              workloads: workloads,
            ),
          ),
        );

        expect(find.textContaining('sess-multi-01'), findsOneWidget);
        expect(find.text('角色 coordinator'), findsOneWidget);

        // 4 global counts.
        expect(
          find.byKey(const Key('xd10_multi_count_workloads')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_multi_count_chunks')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_multi_count_remote')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_multi_count_local')),
          findsOneWidget,
        );

        // Peer slot usage chips.
        expect(find.textContaining('peer-gpu-1'), findsOneWidget);
        expect(find.textContaining('peer-gpu-2'), findsOneWidget);

        // 64-hex scheduleSha256.
        final shaText = tester.widget<Text>(
          find.byKey(const Key('xd10_multi_schedule_sha256')),
        );
        expect(shaText.data, expected.scheduleSha256);
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(shaText.data!), isTrue);

        // Ranked workload cards in dispatchRank order.
        for (final entry in expected.scheduledWorkloads) {
          expect(
            find.byKey(Key('xd10_multi_workload_card_${entry.dispatchRank}')),
            findsOneWidget,
          );
          expect(
            find.textContaining(entry.partitionPlan.workloadId),
            findsOneWidget,
          );
        }

        // 3 non-dismissible honesty badges.
        expect(
          find.text('直接 RTC 不可用 (directRtcAvailable=false)'),
          findsOneWidget,
        );
        expect(find.text('仅云端 Linux 验证'), findsOneWidget);
        expect(find.text('六端真机未验收'), findsOneWidget);

        // Verify worker initialLocalRole is displayed honestly without rewriting.
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-multi-worker',
              initialLocalRole: ComputeSessionRole.worker,
              peers: peers,
              workloads: workloads,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('角色 worker'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: switching localRole between coordinator and standalone recomputes schedule, updates SHA-256 & drops remote chunks to 0',
      (WidgetTester tester) async {
        final peers = _buildPeers();
        final workloads = _buildWorkloads();
        final reported = <ComputeSessionMultiWorkloadSchedule>[];

        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-multi-02',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: peers,
              workloads: workloads,
              onScheduleChanged: reported.add,
            ),
          ),
        );

        final shaCoordinator = tester
            .widget<Text>(find.byKey(const Key('xd10_multi_schedule_sha256')))
            .data!;

        // Switch to standalone.
        await tester.tap(
          find.byKey(const Key('xd10_multi_role_standalone')),
        );
        await tester.pumpAndSettle();

        final shaStandalone = tester
            .widget<Text>(find.byKey(const Key('xd10_multi_schedule_sha256')))
            .data!;
        expect(shaStandalone, isNot(shaCoordinator));
        expect(reported, isNotEmpty);
        expect(reported.last.localRole, ComputeSessionRole.standalone);
        expect(reported.last.totalRemoteChunkCount, 0);
        expect(find.text('角色 standalone'), findsOneWidget);

        // Switch back to coordinator.
        await tester.tap(
          find.byKey(const Key('xd10_multi_role_coordinator')),
        );
        await tester.pumpAndSettle();
        final shaBack = tester
            .widget<Text>(find.byKey(const Key('xd10_multi_schedule_sha256')))
            .data!;
        expect(shaBack, shaCoordinator);
        expect(reported.last.totalRemoteChunkCount, greaterThan(0));
      },
    );

    testWidgets(
      'T3: priority filter chips work, all controls >= 48x48dp, zero direct-RTC toggle, and fail-closed on invalid input',
      (WidgetTester tester) async {
        final peers = _buildPeers();
        final workloads = _buildWorkloads();

        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-multi-03',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: peers,
              workloads: workloads,
            ),
          ),
        );

        // All interactive controls >= 48x48dp.
        for (final key in const <Key>[
          Key('xd10_multi_role_coordinator'),
          Key('xd10_multi_role_standalone'),
          Key('xd10_multi_filter_all'),
          Key('xd10_multi_filter_critical'),
          Key('xd10_multi_filter_high'),
          Key('xd10_multi_filter_normal'),
          Key('xd10_multi_filter_background'),
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.width,
            greaterThanOrEqualTo(48.0),
            reason: '$key width ${size.width} < 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(48.0),
            reason: '$key height ${size.height} < 48dp',
          );
        }

        // Filter to critical only.
        await tester.tap(find.byKey(const Key('xd10_multi_filter_critical')));
        await tester.pumpAndSettle();
        expect(find.textContaining('wl-crit-01'), findsOneWidget);
        expect(find.textContaining('wl-high-01'), findsNothing);
        expect(find.textContaining('wl-bg-01'), findsNothing);

        // Filter to background only.
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_filter_background')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('xd10_multi_filter_background')));
        await tester.pumpAndSettle();
        expect(find.textContaining('wl-bg-01'), findsOneWidget);
        expect(find.textContaining('wl-crit-01'), findsNothing);

        // Zero direct-RTC enable/bypass switches.
        expect(find.textContaining('启用直接 RTC'), findsNothing);
        expect(find.textContaining('开启直连 RTC'), findsNothing);

        // Fail-closed on invalid input (blank sessionId).
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: '   ',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: peers,
              workloads: workloads,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('xd10_multi_workload_error_card')),
          findsOneWidget,
        );
      },
    );
  });
}
