import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_workload_checkpoint_resume_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  ComputePeerCapabilityProfile makePeer(
    String id, {
    bool online = true,
    bool acceptsRemoteJobs = true,
    bool hasLgplHardwareLane = true,
    bool hasLgplCpuLane = true,
    bool gplBlocked = false,
    int activeJobs = 0,
    int maxConcurrentJobs = 2,
  }) {
    return ComputePeerCapabilityProfile(
      peerId: id,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      hasLgplHardwareLane: hasLgplHardwareLane,
      hasLgplCpuLane: hasLgplCpuLane,
      gplBlocked: gplBlocked,
      activeJobs: activeJobs,
      maxConcurrentJobs: maxConcurrentJobs,
      realDeviceVerified: false,
    );
  }

  ComputeWorkloadPartitionPlan buildThreeChunkPlan({
    String sessionId = 'sess-ui-cp-20',
    String workloadId = 'wl-ui-render-20',
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      peers: <ComputePeerCapabilityProfile>[
        makePeer('peer-a', maxConcurrentJobs: 2),
        makePeer('peer-b', maxConcurrentJobs: 2),
      ],
      request: ComputeWorkloadPartitionRequest(
        workloadId: workloadId,
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 3000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 500000,
        maxChunks: 4,
      ),
    );
  }

  ComputeWorkloadAssemblyReport buildMixedReport(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    final c0 = plan.chunks[0];
    final c2 = plan.chunks[2];
    assembler.recordChunkSuccess(
      jobId: c0.jobId,
      startUs: c0.startUs,
      endUs: c0.endUs,
      artifactDigest: 'a' * 64,
      producedByPeerId: c0.decision.selectedPeerId,
      executedViaLocalFallback:
          c0.decision.executionMode == ComputeExecutionMode.localFallback,
    );
    assembler.recordChunkFailure(
      jobId: c2.jobId,
      failureReason: 'peer_timeout',
      failedPeerId: c2.decision.selectedPeerId,
    );
    return assembler.buildReport();
  }

  Widget wrapInTestHost(Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 1080,
          height: 900,
          child: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  void expectThreeHonestyBadges(WidgetTester tester) {
    expect(find.textContaining('直接 RTC 候选不可用'), findsOneWidget);
    expect(find.textContaining('仅云端 Linux 验证'), findsOneWidget);
    expect(find.textContaining('六端真机未验收'), findsOneWidget);
    expect(find.textContaining('启用直接 RTC'), findsNothing);
    expect(find.textContaining('重试直接 RTC'), findsNothing);
  }

  group('CrossDeviceWorkloadCheckpointResumeStrip (P0 UI Batch 20 TDD)', () {
    testWidgets(
      'T1: captures mixed completed/pending/failed checkpoint, renders digests, enforces >=48x48dp controls, preserves initial worker role, and switches inline role/filters',
      (WidgetTester tester) async {
        final plan = buildThreeChunkPlan();
        final report = buildMixedReport(plan);
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 2),
          makePeer('peer-b', maxConcurrentJobs: 1),
        ];

        final expectedCheckpoint =
            ComputeSessionWorkloadCheckpointPlanner.capture(
              partitionPlan: plan,
              assemblyReport: report,
            );
        final expectedWorkerResume =
            ComputeSessionWorkloadCheckpointPlanner.planResume(
              checkpoint: expectedCheckpoint,
              localRole: ComputeSessionRole.worker,
              availablePeers: peers,
            );
        final expectedCoordinatorResume =
            ComputeSessionWorkloadCheckpointPlanner.planResume(
              checkpoint: expectedCheckpoint,
              localRole: ComputeSessionRole.coordinator,
              availablePeers: peers,
            );
        final expectedStandaloneResume =
            ComputeSessionWorkloadCheckpointPlanner.planResume(
              checkpoint: expectedCheckpoint,
              localRole: ComputeSessionRole.standalone,
              availablePeers: peers,
            );

        await tester.pumpWidget(
          wrapInTestHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: plan,
              assemblyReport: report,
              availablePeers: peers,
              initialLocalRole: ComputeSessionRole.worker,
            ),
          ),
        );

        // Error card must not appear in healthy capture + resume state.
        expect(
          find.byKey(const Key('xd10_checkpoint_resume_error_card')),
          findsNothing,
        );

        // Preserves initialLocalRole == worker honestly on first frame.
        expect(find.textContaining('当前角色：worker'), findsOneWidget);
        expect(
          find.textContaining(expectedCheckpoint.checkpointSha256),
          findsWidgets,
        );
        expect(
          find.textContaining(expectedWorkerResume.resumePlanSha256),
          findsOneWidget,
        );

        // Preserved chunk 0 and resumed chunks 1 & 2 are rendered.
        expect(
          find.byKey(const Key('xd10_checkpoint_preserved_0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resumed_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resumed_2')),
          findsOneWidget,
        );

        // Touch target check (>= 48x48dp) for all inline chips.
        for (final keyName in <String>[
          'xd10_checkpoint_role_coordinator',
          'xd10_checkpoint_role_standalone',
          'xd10_checkpoint_filter_all',
          'xd10_checkpoint_filter_preserved',
          'xd10_checkpoint_filter_resumed',
        ]) {
          final size = tester.getSize(find.byKey(Key(keyName)));
          expect(
            size.width,
            greaterThanOrEqualTo(48.0),
            reason: '$keyName width must be >= 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(48.0),
            reason: '$keyName height must be >= 48dp',
          );
        }

        // Inline filter: preserved only.
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_filter_preserved')),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('xd10_checkpoint_preserved_0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resumed_1')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resumed_2')),
          findsNothing,
        );

        // Inline filter: resumed only.
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_filter_resumed')),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('xd10_checkpoint_preserved_0')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resumed_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resumed_2')),
          findsOneWidget,
        );

        // Back to all & switch role -> coordinator.
        await tester.tap(find.byKey(const Key('xd10_checkpoint_filter_all')));
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_role_coordinator')),
        );
        await tester.pump();
        expect(find.textContaining('当前角色：coordinator'), findsOneWidget);
        expect(
          find.textContaining(expectedCoordinatorResume.resumePlanSha256),
          findsOneWidget,
        );

        // Switch role -> standalone: all unfinished chunks become localFallback (remote == 0).
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_role_standalone')),
        );
        await tester.pump();
        expect(find.textContaining('当前角色：standalone'), findsOneWidget);
        expect(
          find.textContaining(expectedStandaloneResume.resumePlanSha256),
          findsOneWidget,
        );
        expect(expectedStandaloneResume.resumedRemoteCount, 0);
        expect(find.textContaining('远端重派 0'), findsOneWidget);

        expectThreeHonestyBadges(tester);
      },
    );

    testWidgets(
      'T2: fromCheckpointJson fails closed on tampered checkpointSha256 or forged directRtcAvailable with inline error card and 3 honesty badges',
      (WidgetTester tester) async {
        final plan = buildThreeChunkPlan();
        final report = buildMixedReport(plan);
        final validCheckpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: plan,
          assemblyReport: report,
        );

        // Case A: tampered checkpointSha256.
        final tamperedDigestJson = Map<String, Object?>.of(
          validCheckpoint.toJson(),
        )..['checkpointSha256'] = '0' * 64;

        await tester.pumpWidget(
          wrapInTestHost(
            CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson(
              checkpointJson: tamperedDigestJson,
              availablePeers: <ComputePeerCapabilityProfile>[
                makePeer('peer-a'),
              ],
            ),
          ),
        );

        expect(
          find.byKey(const Key('xd10_checkpoint_resume_error_card')),
          findsOneWidget,
        );
        expect(find.textContaining('FormatException'), findsOneWidget);
        expectThreeHonestyBadges(tester);

        // Case B: forged directRtcAvailable == true.
        final forgedHonestyJson = Map<String, Object?>.of(
          validCheckpoint.toJson(),
        )..['directRtcAvailable'] = true;

        await tester.pumpWidget(
          wrapInTestHost(
            CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson(
              checkpointJson: forgedHonestyJson,
              availablePeers: <ComputePeerCapabilityProfile>[
                makePeer('peer-a'),
              ],
            ),
          ),
        );

        expect(
          find.byKey(const Key('xd10_checkpoint_resume_error_card')),
          findsOneWidget,
        );
        expect(find.textContaining('directRtcAvailable'), findsWidgets);
        expectThreeHonestyBadges(tester);
      },
    );

    testWidgets(
      'T3: default constructor fails closed on mismatched partitionPlan/assemblyReport or duplicate peerId (ArgumentError) with inline error card and 3 honesty badges',
      (WidgetTester tester) async {
        final planA = buildThreeChunkPlan(
          sessionId: 'sess-a',
          workloadId: 'wl-a',
        );
        final planB = buildThreeChunkPlan(
          sessionId: 'sess-b',
          workloadId: 'wl-b',
        );
        final reportB = buildMixedReport(planB);

        // Case A: mismatched partitionPlan vs assemblyReport.
        await tester.pumpWidget(
          wrapInTestHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: planA,
              assemblyReport: reportB,
              availablePeers: <ComputePeerCapabilityProfile>[
                makePeer('peer-a'),
              ],
            ),
          ),
        );

        expect(
          find.byKey(const Key('xd10_checkpoint_resume_error_card')),
          findsOneWidget,
        );
        expect(find.textContaining('ArgumentError'), findsOneWidget);
        expectThreeHonestyBadges(tester);

        // Case B: duplicate peerId in availablePeers.
        final reportA = buildMixedReport(planA);
        await tester.pumpWidget(
          wrapInTestHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: planA,
              assemblyReport: reportA,
              availablePeers: <ComputePeerCapabilityProfile>[
                makePeer('dup-peer'),
                makePeer('dup-peer'),
              ],
            ),
          ),
        );

        expect(
          find.byKey(const Key('xd10_checkpoint_resume_error_card')),
          findsOneWidget,
        );
        expect(find.textContaining('duplicate peerId'), findsOneWidget);
        expectThreeHonestyBadges(tester);
      },
    );
  });
}
