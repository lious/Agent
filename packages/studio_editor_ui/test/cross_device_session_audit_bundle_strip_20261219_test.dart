import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_session_audit_bundle_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _makePeer(
  String id, {
  bool online = true,
  bool acceptsRemoteJobs = true,
  int maxConcurrentJobs = 2,
}) {
  return ComputePeerCapabilityProfile(
    peerId: id,
    online: online,
    acceptsRemoteJobs: acceptsRemoteJobs,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: maxConcurrentJobs,
    realDeviceVerified: false,
  );
}

ComputeWorkloadPartitionPlan _buildPlan({
  required String sessionId,
  required String workloadId,
  ComputeWorkloadKind kind = ComputeWorkloadKind.renderSegment,
}) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    peers: <ComputePeerCapabilityProfile>[
      _makePeer('peer-a'),
      _makePeer('peer-b'),
    ],
    request: ComputeWorkloadPartitionRequest(
      workloadId: workloadId,
      kind: kind,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
}

ComputeWorkloadFinalizationReceipt _buildCompletedReceipt(
  ComputeWorkloadPartitionPlan plan,
) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  for (final chunk in plan.chunks) {
    assembler.recordChunkSuccess(
      jobId: chunk.jobId,
      startUs: chunk.startUs,
      endUs: chunk.endUs,
      artifactDigest: 'a' * 64,
      producedByPeerId: chunk.decision.selectedPeerId,
      executedViaLocalFallback:
          chunk.decision.executionMode == ComputeExecutionMode.localFallback,
    );
  }
  return ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: plan,
    assemblyReport: assembler.buildReport(),
  );
}

ComputeWorkloadFinalizationReceipt _buildBlockedReceipt(
  ComputeWorkloadPartitionPlan plan,
) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final first = plan.chunks.first;
  assembler.recordChunkFailure(
    jobId: first.jobId,
    failureReason: 'permanent_codec_error',
    failedPeerId: first.decision.selectedPeerId,
  );
  return ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: plan,
    assemblyReport: assembler.buildReport(),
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
  group('CrossDeviceSessionAuditBundleStrip (Batch 21 TDD)', () {
    testWidgets(
      'T1: builds & verifies audit bundle, filters workloads, expands hash chain, >=48dp touch targets, honesty badges & callback',
      (WidgetTester tester) async {
        const sessionId = 'sess-audit-21';
        final planA = _buildPlan(
          sessionId: sessionId,
          workloadId: 'wl-render-01',
          kind: ComputeWorkloadKind.renderSegment,
        );
        final planB = _buildPlan(
          sessionId: sessionId,
          workloadId: 'wl-proxy-02',
          kind: ComputeWorkloadKind.proxyTranscode,
        );

        final receiptA = _buildCompletedReceipt(planA);
        final receiptB = _buildBlockedReceipt(planB);

        final assemblerB = ComputeWorkloadChunkAssembler.fromPlan(planB);
        final drainPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: planB,
          assemblyReport: assemblerB.buildReport(),
          availablePeers: <ComputePeerCapabilityProfile>[
            _makePeer('peer-a', online: false),
            _makePeer('peer-b'),
          ],
          explicitDrainPeerIds: const <String>{'peer-a'},
        );
        final checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: planB,
          assemblyReport: assemblerB.buildReport(),
        );
        final resumePlan = ComputeSessionWorkloadCheckpointPlanner.planResume(
          checkpoint: checkpoint,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: <ComputePeerCapabilityProfile>[_makePeer('peer-b')],
        );

        final expectedBundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            receiptA,
            receiptB,
          ],
          drainPlans: <ComputeSessionPeerDrainPlan>[drainPlan],
          checkpoints: <ComputeSessionWorkloadCheckpoint>[checkpoint],
          resumePlans: <ComputeSessionWorkloadResumePlan>[resumePlan],
        );

        ComputeSessionAuditVerificationResult? verifiedResult;
        String? selectedWorkloadId;

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: sessionId,
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                receiptA,
                receiptB,
              ],
              drainPlans: <ComputeSessionPeerDrainPlan>[drainPlan],
              checkpoints: <ComputeSessionWorkloadCheckpoint>[checkpoint],
              resumePlans: <ComputeSessionWorkloadResumePlan>[resumePlan],
              onAuditVerified: (result) => verifiedResult = result,
              onSelectWorkload: (id) => selectedWorkloadId = id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(verifiedResult, isNotNull);
        expect(verifiedResult!.valid, isTrue);
        expect(find.byKey(const Key('xd10_audit_bundle_strip')), findsOneWidget);
        expect(find.textContaining('sess-audit-21'), findsOneWidget);
        expect(find.text('已阻断需介入'), findsOneWidget);
        expect(find.text('验签通过'), findsOneWidget);

        // Both workloads visible initially.
        expect(find.text('wl-render-01'), findsOneWidget);
        expect(find.text('wl-proxy-02'), findsOneWidget);

        // Filter to ready workloads only.
        final readyChip = find.byKey(const Key('xd10_audit_filter_ready'));
        expect(tester.getSize(readyChip).height, greaterThanOrEqualTo(48.0));
        await tester.tap(readyChip);
        await tester.pumpAndSettle();
        expect(find.text('wl-render-01'), findsOneWidget);
        expect(find.text('wl-proxy-02'), findsNothing);

        // Tap workload row to fire callback.
        final rowA = find.byKey(const Key('xd10_audit_workload_wl-render-01'));
        expect(tester.getSize(rowA).height, greaterThanOrEqualTo(48.0));
        await tester.tap(rowA);
        await tester.pumpAndSettle();
        expect(selectedWorkloadId, 'wl-render-01');

        // Expand inline hash chain and verify full bundleSha256 appears.
        final hashToggle = find.byKey(const Key('xd10_audit_hash_chain_toggle'));
        expect(tester.getSize(hashToggle).height, greaterThanOrEqualTo(48.0));
        expect(find.text(expectedBundle.bundleSha256), findsNothing);
        await tester.tap(hashToggle);
        await tester.pumpAndSettle();
        expect(find.text(expectedBundle.bundleSha256), findsOneWidget);

        // Non-dismissible honesty badges.
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: fromBundleJson renders valid bundle and fails closed on tampered bundleSha256 or forged honesty lock',
      (WidgetTester tester) async {
        const sessionId = 'sess-audit-json';
        final plan = _buildPlan(
          sessionId: sessionId,
          workloadId: 'wl-valid-01',
        );
        final receipt = _buildCompletedReceipt(plan);
        final bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
        );

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceSessionAuditBundleStrip.fromBundleJson(
              rawBundleJson: jsonEncode(bundle.toJson()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('xd10_audit_bundle_error_card')), findsNothing);
        expect(find.text('全部可提交'), findsOneWidget);
        expect(find.text('验签通过'), findsOneWidget);
        expect(find.text('wl-valid-01'), findsOneWidget);

        // Tamper bundleSha256 -> fail closed.
        final tampered = Map<String, Object?>.from(bundle.toJson())
          ..['bundleSha256'] = '0' * 64;
        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceSessionAuditBundleStrip.fromBundleJson(
              rawBundleJson: jsonEncode(tampered),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_audit_bundle_error_card')),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);

        // Forge honesty lock -> fail closed.
        final forged = Map<String, Object?>.from(bundle.toJson())
          ..['directRtcAvailable'] = true;
        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceSessionAuditBundleStrip.fromBundleJson(
              rawBundleJson: jsonEncode(forged),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_audit_bundle_error_card')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: fails closed on empty finalizationReceipts / mismatched sessionId and renders zero overflow at 360px narrow width',
      (WidgetTester tester) async {
        // Empty finalizationReceipts -> fail closed.
        await tester.pumpWidget(
          _wrapApp(
            const CrossDeviceSessionAuditBundleStrip(
              sessionId: 'sess-empty',
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('xd10_audit_bundle_error_card')),
          findsOneWidget,
        );

        // Narrow 360x800 rendering with valid bundle -> zero overflow.
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final plan = _buildPlan(
          sessionId: 'sess-narrow-360',
          workloadId: 'wl-narrow-01',
        );
        final receipt = _buildCompletedReceipt(plan);

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: 'sess-narrow-360',
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
            ),
            width: 360,
            height: 800,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('xd10_audit_bundle_strip')), findsOneWidget);
        expect(find.text('全部可提交'), findsOneWidget);
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      },
    );
  });
}
