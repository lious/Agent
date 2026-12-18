import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_peer_drain_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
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

({
  ComputeWorkloadPartitionPlan partitionPlan,
  ComputeWorkloadAssemblyReport assemblyReport,
  List<ComputePeerCapabilityProfile> initialPeers,
}) _buildDrainFixture() {
  final initialPeers = <ComputePeerCapabilityProfile>[
    _peer('peer-a', maxConcurrentJobs: 3),
    _peer('peer-b', maxConcurrentJobs: 2),
  ];
  final partitionPlan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-ui-drain-01',
    localRole: ComputeSessionRole.coordinator,
    peers: initialPeers,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-ui-drain-01',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 5000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 1000000,
    ),
  );
  final peerAChunks = partitionPlan.chunks
      .where((c) => c.decision.selectedPeerId == 'peer-a')
      .toList();
  final peerBChunks = partitionPlan.chunks
      .where((c) => c.decision.selectedPeerId == 'peer-b')
      .toList();

  final assembler = ComputeWorkloadChunkAssembler.fromPlan(partitionPlan);
  assembler.recordChunkSuccess(
    jobId: peerAChunks[0].jobId,
    startUs: peerAChunks[0].startUs,
    endUs: peerAChunks[0].endUs,
    artifactDigest: 'sha256:ui-drain-a0',
    producedByPeerId: 'peer-a',
  );
  assembler.recordChunkFailure(
    jobId: peerBChunks[0].jobId,
    failureReason: 'worker timeout',
  );
  return (
    partitionPlan: partitionPlan,
    assemblyReport: assembler.buildReport(),
    initialPeers: initialPeers,
  );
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
  group('CrossDevicePeerDrainStrip (P0 UI Batch 17 TDD)', () {
    testWidgets(
      'T1: renders summary, five counts, 64-hex planSha256, evacuation cards & 3 non-dismissible honesty badges',
      (WidgetTester tester) async {
        final fixture = _buildDrainFixture();
        final expectedPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: fixture.partitionPlan,
          assemblyReport: fixture.assemblyReport,
          availablePeers: fixture.initialPeers,
          explicitDrainPeerIds: const <String>{'peer-a'},
        );

        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fixture.partitionPlan,
              assemblyReport: fixture.assemblyReport,
              availablePeers: fixture.initialPeers,
              initialExplicitDrainPeerIds: const <String>{'peer-a'},
            ),
          ),
        );

        expect(find.textContaining('sess-ui-drain-01'), findsOneWidget);
        expect(find.textContaining('作业 wl-ui-drain-01'), findsOneWidget);
        expect(find.textContaining('proxyTranscode'), findsOneWidget);
        expect(find.textContaining('coordinator'), findsOneWidget);

        // Five counts from plan.
        expect(
          find.byKey(const Key('xd10_drain_count_reassigned')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_drain_count_local_fallback')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_drain_count_preserved_completed')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_drain_count_unaffected_pending')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_drain_count_skipped_failed')),
          findsOneWidget,
        );

        // Deterministic 64-hex planSha256 matches planner output.
        final shaText = tester.widget<Text>(
          find.byKey(const Key('xd10_drain_plan_sha256')),
        );
        expect(shaText.data, expectedPlan.planSha256);
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(shaText.data!), isTrue);

        // Two evacuated pending assignments from peer-a (1 peer-b, 1 localFallback).
        for (final evac in expectedPlan.evacuatedAssignments) {
          expect(
            find.byKey(Key('xd10_drain_evac_card_${evac.chunkIndex}')),
            findsOneWidget,
          );
          expect(find.textContaining(evac.jobId), findsOneWidget);
        }

        // 3 non-dismissible honesty badges.
        expect(
          find.text('直接 RTC 不可用 (directRtcAvailable=false)'),
          findsOneWidget,
        );
        expect(find.text('仅云端 Linux 验证'), findsOneWidget);
        expect(find.text('六端真机未验收'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: toggling explicit drain peer chip and evacuateOfflineOrIneligiblePeers recomputes plan & updates planSha256',
      (WidgetTester tester) async {
        final fixture = _buildDrainFixture();
        // Make peer-b offline so toggling evacuateOfflineOrIneligiblePeers changes the plan.
        final peersWithOfflineB = <ComputePeerCapabilityProfile>[
          _peer('peer-a', maxConcurrentJobs: 3),
          _peer('peer-b', online: false, maxConcurrentJobs: 2),
        ];
        final reportedPlans = <ComputeSessionPeerDrainPlan>[];

        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fixture.partitionPlan,
              assemblyReport: fixture.assemblyReport,
              availablePeers: peersWithOfflineB,
              initialExplicitDrainPeerIds: const <String>{},
              initialEvacuateOfflineOrIneligiblePeers: true,
              onPlanChanged: reportedPlans.add,
            ),
          ),
        );

        final shaInitial = tester
            .widget<Text>(find.byKey(const Key('xd10_drain_plan_sha256')))
            .data!;

        // Tap peer-a chip to explicitly drain peer-a.
        await tester.tap(find.byKey(const Key('xd10_drain_peer_chip_peer-a')));
        await tester.pumpAndSettle();

        final shaAfterExplicitA = tester
            .widget<Text>(find.byKey(const Key('xd10_drain_plan_sha256')))
            .data!;
        expect(shaAfterExplicitA, isNot(shaInitial));
        expect(reportedPlans, isNotEmpty);
        expect(reportedPlans.last.drainedPeerIds, contains('peer-a'));

        // Toggle evacuateOfflineOrIneligiblePeers off -> peer-b is no longer auto-evacuated.
        await tester.tap(
          find.byKey(const Key('xd10_drain_toggle_auto_evacuate')),
        );
        await tester.pumpAndSettle();

        final shaAfterToggleOff = tester
            .widget<Text>(find.byKey(const Key('xd10_drain_plan_sha256')))
            .data!;
        expect(shaAfterToggleOff, isNot(shaAfterExplicitA));
        expect(reportedPlans.last.drainedPeerIds, <String>['peer-a']);
      },
    );

    testWidgets(
      'T3: destination filter chips work, all controls >= 48x48dp, zero direct-RTC toggle, and fail-closed on invalid input',
      (WidgetTester tester) async {
        final fixture = _buildDrainFixture();
        final expectedPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: fixture.partitionPlan,
          assemblyReport: fixture.assemblyReport,
          availablePeers: fixture.initialPeers,
          explicitDrainPeerIds: const <String>{'peer-a'},
        );
        final remoteEvac = expectedPlan.evacuatedAssignments.firstWhere(
          (e) => e.decision.executionMode == ComputeExecutionMode.peerOffload,
        );
        final localEvac = expectedPlan.evacuatedAssignments.firstWhere(
          (e) => e.decision.executionMode == ComputeExecutionMode.localFallback,
        );

        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fixture.partitionPlan,
              assemblyReport: fixture.assemblyReport,
              availablePeers: fixture.initialPeers,
              initialExplicitDrainPeerIds: const <String>{'peer-a'},
            ),
          ),
        );

        // Verify >= 48x48dp touch target on all interactive controls.
        for (final key in const <Key>[
          Key('xd10_drain_toggle_auto_evacuate'),
          Key('xd10_drain_peer_chip_peer-a'),
          Key('xd10_drain_peer_chip_peer-b'),
          Key('xd10_drain_filter_all'),
          Key('xd10_drain_filter_reassigned'),
          Key('xd10_drain_filter_local_fallback'),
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

        // Filter: reassigned to healthy peer only.
        await tester.tap(find.byKey(const Key('xd10_drain_filter_reassigned')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(Key('xd10_drain_evac_card_${remoteEvac.chunkIndex}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('xd10_drain_evac_card_${localEvac.chunkIndex}')),
          findsNothing,
        );

        // Filter: localFallback only.
        await tester.tap(
          find.byKey(const Key('xd10_drain_filter_local_fallback')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(Key('xd10_drain_evac_card_${remoteEvac.chunkIndex}')),
          findsNothing,
        );
        expect(
          find.byKey(Key('xd10_drain_evac_card_${localEvac.chunkIndex}')),
          findsOneWidget,
        );

        // Zero direct-RTC enable/bypass switches.
        expect(find.textContaining('启用直接 RTC'), findsNothing);
        expect(find.textContaining('开启直连 RTC'), findsNothing);

        // Fail-closed on invalid input (duplicate peerId in availablePeers).
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fixture.partitionPlan,
              assemblyReport: fixture.assemblyReport,
              availablePeers: <ComputePeerCapabilityProfile>[
                _peer('peer-a'),
                _peer('peer-a'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_drain_error_card')), findsOneWidget);
      },
    );
  });
}
