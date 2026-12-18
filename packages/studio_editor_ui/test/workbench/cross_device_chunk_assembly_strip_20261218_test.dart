import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_chunk_assembly_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputeWorkloadPartitionPlan _makePlan() {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-b13',
    localRole: ComputeSessionRole.coordinator,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-b13',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 30000000,
      targetChunkDurationUs: 10000000,
      minChunkDurationUs: 1000000,
      maxChunks: 16,
    ),
    peers: const <ComputePeerCapabilityProfile>[
      ComputePeerCapabilityProfile(
        peerId: 'peer-linux-a',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
    ],
  );
}

void main() {
  group('CrossDeviceChunkAssemblyStrip (Batch 13 TDD)', () {
    testWidgets(
      'T1: renders out-of-order chunk states, inline status filters, assemblyReady gate, and retry callback',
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
          artifactDigest: 'sha256-chunk0',
          producedByPeerId: 'peer-linux-a',
        );
        assembler.recordChunkFailure(
          jobId: c1.jobId,
          failureReason: 'WORKER_TIMEOUT',
          failedPeerId: 'peer-linux-a',
        );

        List<ComputeJobRequirement>? collected;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrossDeviceChunkAssemblyStrip(
                  assembler: assembler,
                  onCollectRetryRequirements: (reqs) => collected = reqs,
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(CrossDeviceChunkAssemblyStrip.honestyBannerKey), findsOneWidget);
        expect(find.textContaining('FAILED_CHUNKS_REQUIRING_RETRY'), findsOneWidget);
        expect(find.textContaining('sha256-chunk0'), findsOneWidget);
        expect(find.textContaining('WORKER_TIMEOUT'), findsOneWidget);

        // Filter to failed only.
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.filterFailedKey));
        await tester.pump();
        expect(find.textContaining('WORKER_TIMEOUT'), findsOneWidget);
        expect(find.textContaining('sha256-chunk0'), findsNothing);

        // Collect retry requirements (c1 failed + c2 pending = 2 items).
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.collectRetryButtonKey));
        await tester.pump();
        expect(collected, isNotNull);
        expect(collected!.length, 2);
      },
    );

    testWidgets(
      'T2: fail-closed inline block catches StateError from conflicting digest replay',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plan = _makePlan();
        final c0 = plan.chunks[0];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrossDeviceChunkAssemblyStrip.fromBuilder(
                  assemblerBuilder: () {
                    final a = ComputeWorkloadChunkAssembler.fromPlan(plan);
                    a.recordChunkSuccess(
                      jobId: c0.jobId,
                      startUs: c0.startUs,
                      endUs: c0.endUs,
                      artifactDigest: 'sha256-first',
                      producedByPeerId: 'peer-linux-a',
                    );
                    // Conflicting digest triggers StateError.
                    a.recordChunkSuccess(
                      jobId: c0.jobId,
                      startUs: c0.startUs,
                      endUs: c0.endUs,
                      artifactDigest: 'sha256-conflict',
                      producedByPeerId: 'peer-linux-a',
                    );
                    return a;
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(CrossDeviceChunkAssemblyStrip.failClosedBlockKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.honestyBannerKey), findsOneWidget);
      },
    );

    testWidgets(
      'T3: locks directRtcAvailable=false & verifiedOnLinuxOnly=true banner, zero RTC toggle, >=48x48dp targets',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(_makePlan());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CrossDeviceChunkAssemblyStrip(
                  assembler: assembler,
                  onCollectRetryRequirements: (_) {},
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
          CrossDeviceChunkAssemblyStrip.filterAllKey,
          CrossDeviceChunkAssemblyStrip.filterCompletedKey,
          CrossDeviceChunkAssemblyStrip.filterFailedKey,
          CrossDeviceChunkAssemblyStrip.filterPendingKey,
          CrossDeviceChunkAssemblyStrip.collectRetryButtonKey,
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
      },
    );
  });
}
