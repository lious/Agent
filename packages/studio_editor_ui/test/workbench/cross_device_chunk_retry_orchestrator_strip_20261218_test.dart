import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

List<ComputePeerCapabilityProfile> _peers() =>
    const <ComputePeerCapabilityProfile>[
      ComputePeerCapabilityProfile(
        peerId: 'peer-a',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
      ComputePeerCapabilityProfile(
        peerId: 'peer-b',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
    ];

ComputeWorkloadPartitionPlan _makePlan({String sessionId = 'sess-b14'}) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-b14',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 30000000,
      targetChunkDurationUs: 10000000,
      minChunkDurationUs: 1000000,
      maxChunks: 16,
    ),
    peers: _peers(),
  );
}

void main() {
  group('CrossDeviceChunkRetryOrchestratorStrip (Batch 14 TDD)', () {
    testWidgets(
      'T1: retries only failed chunks, avoids failed peer, and updates inline policy controls live',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plan = _makePlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final c0 = plan.chunks[0];
        final c1 = plan.chunks[1];
        assembler.recordChunkSuccess(
          jobId: c0.jobId,
          startUs: c0.startUs,
          endUs: c0.endUs,
          artifactDigest: 'sha256-c0',
          producedByPeerId: 'peer-a',
        );
        assembler.recordChunkFailure(
          jobId: c1.jobId,
          failureReason: 'NODE_DISCONNECTED',
          failedPeerId: 'peer-a',
        );
        final report = assembler.buildReport();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrossDeviceChunkRetryOrchestratorStrip(
                  partitionPlan: plan,
                  assemblyReport: report,
                  localRole: ComputeSessionRole.coordinator,
                  availablePeers: _peers(),
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.honestyBannerKey), findsOneWidget);
        expect(find.textContaining('跳过已完成 1'), findsOneWidget);
        expect(find.textContaining('跳过待执行 1'), findsOneWidget);
        expect(find.textContaining('peer-b'), findsWidgets);

        // Decrease maxAttemptsPerChunk from 3 -> 2 -> 1 to trigger permanentlyBlockedChunkIds.
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey));
        await tester.pump();
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey));
        await tester.pump();
        expect(find.textContaining('永久阻断分片'), findsOneWidget);

        // Enable fallbackToLocalOnExhausted to escalate exhausted chunk to localFallback.
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.toggleLocalFallbackKey));
        await tester.pump();
        expect(find.textContaining('本地兜底重排 1'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: fail-closed inline block catches ArgumentError on mismatched sessionId',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final planA = _makePlan(sessionId: 'sess-a');
        final planB = _makePlan(sessionId: 'sess-b');
        final reportB = ComputeWorkloadChunkAssembler.fromPlan(planB).buildReport();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrossDeviceChunkRetryOrchestratorStrip(
                  partitionPlan: planA,
                  assemblyReport: reportB,
                  localRole: ComputeSessionRole.coordinator,
                  availablePeers: _peers(),
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.failClosedBlockKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.honestyBannerKey), findsOneWidget);
      },
    );

    testWidgets(
      'T3: locks directRtcAvailable=false & verifiedOnLinuxOnly=true banner, zero Switch, >=48x48dp targets',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plan = _makePlan();
        final report = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrossDeviceChunkRetryOrchestratorStrip(
                  partitionPlan: plan,
                  assemblyReport: report,
                  localRole: ComputeSessionRole.coordinator,
                  availablePeers: _peers(),
                ),
              ),
            ),
          ),
        );

        expect(find.textContaining('directRtcAvailable=false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxOnly=true'), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);

        for (final key in <Key>[
          CrossDeviceChunkRetryOrchestratorStrip.toggleExcludeFailedKey,
          CrossDeviceChunkRetryOrchestratorStrip.toggleLocalFallbackKey,
          CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey,
          CrossDeviceChunkRetryOrchestratorStrip.increaseAttemptsKey,
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
      },
    );
  });
}
