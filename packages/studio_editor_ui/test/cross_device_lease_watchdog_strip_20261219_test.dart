import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _makePeer(String id) {
  return ComputePeerCapabilityProfile(
    peerId: id,
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: 2,
    realDeviceVerified: false,
  );
}

ComputeWorkloadPartitionPlan _buildPlan(List<ComputePeerCapabilityProfile> peers) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-wd-23',
    localRole: ComputeSessionRole.coordinator,
    peers: peers,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-wd-01',
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 3000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
}

Widget _wrapApp(Widget child, {double width = 900, double height = 900}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: SizedBox(
        width: width,
        height: height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  group('CrossDeviceLeaseWatchdogStrip (Batch 23 TDD)', () {
    testWidgets(
      'T1: renders mixed healthy/stale/expired verdicts, filters, inline SHA-256 expand, >=48dp touch targets, callbacks & 3 honesty badges',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
          _makePeer('peer-c'),
        ];
        final plan = _buildPlan(peers);
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final assembly = assembler.buildReport();

        // Assign pending chunk 0 to peer-b with an expired lease, peer-c has no heartbeat sample.
        final firstJob = plan.chunks.first.jobId;
        final heartbeats = <ComputePeerHeartbeatSample>[
          const ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9500),
          const ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 1000),
        ];
        final leases = <ComputeChunkLeaseSample>[
          ComputeChunkLeaseSample(
            jobId: firstJob,
            assignedPeerId: 'peer-b',
            leasedAtMs: 1000,
          ),
        ];

        final expected = ComputeSessionLeaseWatchdog.evaluate(
          partitionPlan: plan,
          assemblyReport: assembly,
          peers: peers,
          heartbeats: heartbeats,
          activeLeases: leases,
          nowMs: 10000,
          heartbeatTimeoutMs: 3000,
          chunkLeaseTtlMs: 4000,
        );

        ComputeSessionLeaseWatchdogReport? reported;
        String? selectedPeerId;

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: heartbeats,
              activeLeases: leases,
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
              onReportReady: (r) => reported = r,
              onSelectPeer: (id) => selectedPeerId = id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(reported, isNotNull);
        expect(reported!.watchdogSha256, expected.watchdogSha256);
        expect(
          find.byKey(const Key('xd10_lease_watchdog_strip')),
          findsOneWidget,
        );
        expect(find.text('peer-a'), findsOneWidget);
        expect(find.text('peer-b'), findsOneWidget);
        expect(find.text('peer-c'), findsOneWidget);
        // peer-c has null heartbeatAgeMs -> fallback copy rendered.
        expect(find.textContaining('无心跳样本'), findsOneWidget);

        // Filter to healthy only.
        final healthyChip = find.byKey(
          const Key('xd10_lease_watchdog_filter_healthy'),
        );
        expect(tester.getSize(healthyChip).height, greaterThanOrEqualTo(48.0));
        await tester.tap(healthyChip);
        await tester.pumpAndSettle();
        expect(find.text('peer-a'), findsOneWidget);
        expect(find.text('peer-b'), findsNothing);

        // Tap peer card -> fires onSelectPeer.
        final peerRow = find.byKey(const Key('xd10_lease_watchdog_peer_peer-a'));
        expect(tester.getSize(peerRow).height, greaterThanOrEqualTo(48.0));
        await tester.tap(peerRow);
        await tester.pumpAndSettle();
        expect(selectedPeerId, 'peer-a');

        // Expand inline SHA-256 digests.
        final hashToggle = find.byKey(
          const Key('xd10_lease_watchdog_hash_toggle'),
        );
        expect(tester.getSize(hashToggle).height, greaterThanOrEqualTo(48.0));
        expect(find.text(expected.watchdogSha256), findsNothing);
        await tester.tap(hashToggle);
        await tester.pumpAndSettle();
        expect(find.text(expected.watchdogSha256), findsOneWidget);
        expect(find.text(expected.drainPlan.planSha256), findsOneWidget);

        // 3 non-dismissible honesty lock badges.
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: preserves initial localRoleOverride and recomputes watchdogSha256 on inline role toggle',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
        ];
        final plan = _buildPlan(peers);
        final assembly = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();

        final reports = <ComputeSessionLeaseWatchdogReport>[];

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[
                ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9500),
                ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 1000),
              ],
              activeLeases: const <ComputeChunkLeaseSample>[],
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
              localRoleOverride: ComputeSessionRole.worker,
              onReportReady: reports.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(reports, hasLength(1));
        final initialSha = reports.first.watchdogSha256;
        expect(find.textContaining('当前角色：工作端'), findsOneWidget);

        final roleToggle = find.byKey(
          const Key('xd10_lease_watchdog_role_toggle'),
        );
        expect(tester.getSize(roleToggle).height, greaterThanOrEqualTo(48.0));
        await tester.tap(roleToggle);
        await tester.pumpAndSettle();

        expect(reports, hasLength(2));
        expect(reports.last.watchdogSha256, isNot(initialSha));
        expect(find.textContaining('当前角色：协调者'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: fails closed on invalid timeout/nowMs (ArgumentError) and renders zero overflow at 360x800',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[_makePeer('peer-a')];
        final plan = _buildPlan(peers);
        final assembly = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[],
              activeLeases: const <ComputeChunkLeaseSample>[],
              nowMs: -1,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_lease_watchdog_error_card')),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);

        // Narrow 360x800 valid rendering -> zero overflow.
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[
                ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9500),
              ],
              activeLeases: const <ComputeChunkLeaseSample>[],
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
            width: 360,
            height: 800,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('xd10_lease_watchdog_strip')),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      },
    );
  });
}
