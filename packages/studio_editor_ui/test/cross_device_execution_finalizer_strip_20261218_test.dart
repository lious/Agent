import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  const peerA = ComputePeerCapabilityProfile(
    peerId: 'peer-a',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    maxConcurrentJobs: 2,
  );
  const peerB = ComputePeerCapabilityProfile(
    peerId: 'peer-b',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    maxConcurrentJobs: 2,
  );

  ComputeWorkloadPartitionPlan buildPlan({String sessionId = 'sess-ui-b15'}) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      peers: const [peerA, peerB],
      request: const ComputeWorkloadPartitionRequest(
        workloadId: 'wl-ui-b15',
        kind: ComputeWorkloadKind.proxyTranscode,
        totalDurationUs: 6000000,
        targetChunkDurationUs: 2000000,
        minChunkDurationUs: 1000000,
      ),
    );
  }

  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF12151C),
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  group('CrossDeviceExecutionFinalizerStrip (Batch 15 TDD)', () {
    testWidgets(
      'T1: readyToCommit renders green commit gate, 64-hex manifestSha256, honesty locks, and >=48x48dp inline filters',
      (tester) async {
        final plan = buildPlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        assembler.recordChunkSuccess(
          jobId: plan.chunks[0].jobId,
          startUs: plan.chunks[0].startUs,
          endUs: plan.chunks[0].endUs,
          artifactDigest: 'sha256:c0-peer-a',
          producedByPeerId: 'peer-a',
        );
        assembler.recordChunkSuccess(
          jobId: plan.chunks[1].jobId,
          startUs: plan.chunks[1].startUs,
          endUs: plan.chunks[1].endUs,
          artifactDigest: 'sha256:c1-peer-b',
          producedByPeerId: 'peer-b',
        );
        assembler.recordChunkSuccess(
          jobId: plan.chunks[2].jobId,
          startUs: plan.chunks[2].startUs,
          endUs: plan.chunks[2].endUs,
          artifactDigest: 'sha256:c2-local',
          executedViaLocalFallback: true,
        );
        final report = assembler.buildReport();

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: report,
            ),
          ),
        );

        expect(find.byKey(const Key('xd10_finalizer_status_badge')), findsOneWidget);
        expect(find.textContaining('可提交交付'), findsOneWidget);
        expect(find.textContaining('directRtcAvailable = false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxOnly = true'), findsOneWidget);
        expect(find.textContaining('sixPlatformHardwareVerified = false'), findsOneWidget);

        final shaWidget = tester.widget<Text>(
          find.byKey(const Key('xd10_finalizer_manifest_sha256')),
        );
        expect(RegExp(r'[0-9a-f]{64}').hasMatch(shaWidget.data ?? ''), isTrue);
        expect(find.textContaining('远端完成：2'), findsOneWidget);
        expect(find.textContaining('本地回退：1'), findsOneWidget);

        final localFilter = find.byKey(const Key('xd10_finalizer_filter_local'));
        expect(localFilter, findsOneWidget);
        final filterSize = tester.getSize(localFilter);
        expect(filterSize.width, greaterThanOrEqualTo(48));
        expect(filterSize.height, greaterThanOrEqualTo(48));

        await tester.tap(localFilter);
        await tester.pump();

        expect(find.textContaining('sha256:c2-local'), findsOneWidget);
        expect(find.textContaining('sha256:c0-peer-a'), findsNothing);
      },
    );

    testWidgets(
      'T2: blockedRequiresIntervention renders null manifestSha256, blockingReasons, zero write switches & zero direct RTC toggle',
      (tester) async {
        final plan = buildPlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        assembler.recordChunkSuccess(
          jobId: plan.chunks[0].jobId,
          startUs: plan.chunks[0].startUs,
          endUs: plan.chunks[0].endUs,
          artifactDigest: 'sha256:c0-ok',
          producedByPeerId: 'peer-a',
        );
        assembler.recordChunkFailure(
          jobId: plan.chunks[1].jobId,
          failureReason: 'PEER_TIMEOUT',
          failedPeerId: 'peer-b',
        );
        final report = assembler.buildReport();

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: report,
            ),
          ),
        );

        expect(find.textContaining('阻断需介入'), findsOneWidget);
        expect(find.textContaining('未就绪（manifestSha256 = null）'), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_blocking_reasons')), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
      },
    );

    testWidgets(
      'T3: mismatched sessionId between plan and assemblyReport fails closed with inline error card',
      (tester) async {
        final planA = buildPlan(sessionId: 'sess-a');
        final planB = buildPlan(sessionId: 'sess-b');
        final reportB = ComputeWorkloadChunkAssembler.fromPlan(planB).buildReport();

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: planA,
              assemblyReport: reportB,
            ),
          ),
        );

        expect(find.byKey(const Key('xd10_finalizer_error_card')), findsOneWidget);
        expect(find.textContaining('输入校验失败'), findsOneWidget);
      },
    );
  });
}
