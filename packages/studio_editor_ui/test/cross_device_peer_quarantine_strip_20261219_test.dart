import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _makePeer(String id, {int maxJobs = 4}) {
  return ComputePeerCapabilityProfile(
    peerId: id,
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: maxJobs,
    realDeviceVerified: false,
  );
}

ComputeSessionLeaseWatchdogReport _buildWatchdogReport({
  required List<ComputePeerCapabilityProfile> peers,
  required List<ComputePeerHeartbeatSample> heartbeats,
  required int nowMs,
}) {
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-q-24',
    localRole: ComputeSessionRole.coordinator,
    peers: peers,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-q-01',
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
  final assembly = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();
  return ComputeSessionLeaseWatchdog.evaluate(
    partitionPlan: plan,
    assemblyReport: assembly,
    peers: peers,
    heartbeats: heartbeats,
    activeLeases: const <ComputeChunkLeaseSample>[],
    nowMs: nowMs,
    heartbeatTimeoutMs: 3000,
    chunkLeaseTtlMs: 4000,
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
  const defaultPolicy = ComputePeerQuarantinePolicy(
    baseCooldownMs: 5000,
    maxCooldownMs: 60000,
    requiredHealthyHeartbeatsForReadmission: 3,
    maxEvacuationsBeforeManualHold: 3,
    probationMaxConcurrentJobs: 1,
  );

  group('CrossDevicePeerQuarantineStrip (Batch 24 TDD)', () {
    testWidgets(
      'T1: renders all 4 admission states, filters, inline SHA-256 expand, >=48dp touch targets, callbacks & 3 honesty badges',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-eligible', maxJobs: 4),
          _makePeer('peer-probation', maxJobs: 4),
          _makePeer('peer-quarantined', maxJobs: 4),
          _makePeer('peer-hold', maxJobs: 4),
        ];
        final wd = _buildWatchdogReport(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-eligible', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-probation', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-quarantined', lastHeartbeatMs: 1000),
            ComputePeerHeartbeatSample(peerId: 'peer-hold', lastHeartbeatMs: 1000),
          ],
          nowMs: 20000,
        );
        final priorHistories = <ComputePeerQuarantineHistory>[
          const ComputePeerQuarantineHistory(
            peerId: 'peer-probation',
            consecutiveEvacuations: 1,
            consecutiveHealthyHeartbeats: 1,
            quarantinedUntilMs: 15000,
            lastEvacuatedAtMs: 10000,
          ),
          const ComputePeerQuarantineHistory(
            peerId: 'peer-hold',
            consecutiveEvacuations: 2,
            consecutiveHealthyHeartbeats: 0,
            quarantinedUntilMs: 18000,
            lastEvacuatedAtMs: 12000,
          ),
        ];

        final expected = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: wd,
          peers: peers,
          priorHistories: priorHistories,
          policy: defaultPolicy,
        );

        ComputeSessionPeerQuarantineReport? reported;
        String? selectedPeer;

        await tester.pumpWidget(
          _wrapApp(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd,
              peers: peers,
              priorHistories: priorHistories,
              policy: defaultPolicy,
              onReportReady: (r) => reported = r,
              onSelectPeer: (id) => selectedPeer = id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(reported, isNotNull);
        expect(reported!.quarantineSha256, expected.quarantineSha256);
        expect(reported!.eligiblePeerIds, contains('peer-eligible'));
        expect(reported!.probationPeerIds, contains('peer-probation'));
        expect(reported!.quarantinedPeerIds, contains('peer-quarantined'));
        expect(reported!.manualHoldPeerIds, contains('peer-hold'));

        expect(
          find.byKey(const Key('xd10_peer_quarantine_strip')),
          findsOneWidget,
        );
        expect(find.text('peer-eligible'), findsOneWidget);
        expect(find.text('peer-probation'), findsOneWidget);
        expect(find.text('peer-quarantined'), findsOneWidget);
        expect(find.text('peer-hold'), findsOneWidget);

        // Filter to probation only.
        final probChip = find.byKey(
          const Key('xd10_peer_quarantine_filter_probation'),
        );
        expect(tester.getSize(probChip).height, greaterThanOrEqualTo(48.0));
        await tester.tap(probChip);
        await tester.pumpAndSettle();
        expect(find.text('peer-probation'), findsOneWidget);
        expect(find.text('peer-eligible'), findsNothing);

        // Tap peer card -> callback fires.
        final peerCard = find.byKey(
          const Key('xd10_peer_quarantine_peer_peer-probation'),
        );
        expect(tester.getSize(peerCard).height, greaterThanOrEqualTo(48.0));
        await tester.tap(peerCard);
        await tester.pumpAndSettle();
        expect(selectedPeer, 'peer-probation');

        // Expand inline SHA-256 digests.
        final hashToggle = find.byKey(
          const Key('xd10_peer_quarantine_hash_toggle'),
        );
        expect(tester.getSize(hashToggle).height, greaterThanOrEqualTo(48.0));
        expect(find.text(expected.quarantineSha256), findsNothing);
        await tester.tap(hashToggle);
        await tester.pumpAndSettle();
        expect(find.text(expected.quarantineSha256), findsOneWidget);
        expect(find.text(expected.sourceWatchdogSha256), findsOneWidget);

        // 3 non-dismissible honesty lock badges.
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: renders nullable quarantinedUntilMs fallback and probation effectiveMaxConcurrentJobs cap',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a', maxJobs: 4),
          _makePeer('peer-b', maxJobs: 4),
        ];
        final wd = _buildWatchdogReport(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 19500),
          ],
          nowMs: 20000,
        );
        final priorHistories = <ComputePeerQuarantineHistory>[
          const ComputePeerQuarantineHistory(
            peerId: 'peer-b',
            consecutiveEvacuations: 1,
            consecutiveHealthyHeartbeats: 1,
            quarantinedUntilMs: 15000,
            lastEvacuatedAtMs: 10000,
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd,
              peers: peers,
              priorHistories: priorHistories,
              policy: defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('无冷却截止'), findsWidgets);
        expect(find.textContaining('有效并发上限 1'), findsOneWidget);
        expect(find.textContaining('有效并发上限 4'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: fails closed on invalid policy/empty peers (ArgumentError) and renders zero overflow at 360x800',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[_makePeer('peer-a')];
        final wd = _buildWatchdogReport(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 19500),
          ],
          nowMs: 20000,
        );

        await tester.pumpWidget(
          _wrapApp(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd,
              peers: peers,
              policy: const ComputePeerQuarantinePolicy(
                baseCooldownMs: 0,
                maxCooldownMs: 60000,
                requiredHealthyHeartbeatsForReadmission: 2,
                maxEvacuationsBeforeManualHold: 3,
                probationMaxConcurrentJobs: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_peer_quarantine_error_card')),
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
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd,
              peers: peers,
              policy: defaultPolicy,
            ),
            width: 360,
            height: 800,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('xd10_peer_quarantine_strip')),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      },
    );
  });
}
