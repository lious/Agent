import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_audit_handoff_comparator.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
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

ComputeWorkloadPartitionPlan _buildPlan({
  required String sessionId,
  required String workloadId,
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
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
}

ComputeWorkloadFinalizationReceipt _buildPartialReceipt(
  ComputeWorkloadPartitionPlan plan, {
  String digestFill = 'a',
}) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final first = plan.chunks.first;
  assembler.recordChunkSuccess(
    jobId: first.jobId,
    startUs: first.startUs,
    endUs: first.endUs,
    artifactDigest: digestFill * 64,
    producedByPeerId: first.decision.selectedPeerId,
    executedViaLocalFallback:
        first.decision.executionMode == ComputeExecutionMode.localFallback,
  );
  return ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: plan,
    assemblyReport: assembler.buildReport(),
  );
}

ComputeWorkloadFinalizationReceipt _buildCompletedReceipt(
  ComputeWorkloadPartitionPlan plan, {
  String digestFill = 'a',
}) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  for (final chunk in plan.chunks) {
    assembler.recordChunkSuccess(
      jobId: chunk.jobId,
      startUs: chunk.startUs,
      endUs: chunk.endUs,
      artifactDigest: digestFill * 64,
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
  group('CrossDeviceAuditHandoffComparatorStrip (Batch 22 TDD)', () {
    testWidgets(
      'T1: monotonic-safe progression renders deltas, inline hash expand, category filters, >=48dp touch targets, callback & 3 honesty badges',
      (WidgetTester tester) async {
        const sessionId = 'sess-handoff-22';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-01');
        final planB = _buildPlan(sessionId: sessionId, workloadId: 'wl-02');

        final baseline = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildPartialReceipt(planA),
          ],
        );
        final candidate = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildCompletedReceipt(planA),
            _buildCompletedReceipt(planB, digestFill: 'b'),
          ],
        );

        final expected = ComputeSessionAuditHandoffComparator.compare(
          baseline: baseline,
          candidate: candidate,
        );

        ComputeSessionAuditHandoffComparison? receivedComparison;
        String? selectedWorkloadId;

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceAuditHandoffComparatorStrip(
              baseline: baseline,
              candidate: candidate,
              onComparisonReady: (c) => receivedComparison = c,
              onSelectWorkload: (id) => selectedWorkloadId = id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(receivedComparison, isNotNull);
        expect(receivedComparison!.isMonotonicSafe, isTrue);
        expect(
          find.byKey(const Key('xd10_handoff_comparator_strip')),
          findsOneWidget,
        );
        expect(find.text('单调安全'), findsOneWidget);
        expect(find.text('wl-01'), findsOneWidget);
        expect(find.text('wl-02'), findsOneWidget);

        // Filter to progressed workloads only.
        final progressedChip = find.byKey(
          const Key('xd10_handoff_filter_progressed'),
        );
        expect(
          tester.getSize(progressedChip).height,
          greaterThanOrEqualTo(48.0),
        );
        await tester.tap(progressedChip);
        await tester.pumpAndSettle();
        expect(find.text('wl-01'), findsOneWidget);
        expect(find.text('wl-02'), findsNothing);

        // Tap workload item -> fires callback.
        final wlRow = find.byKey(const Key('xd10_handoff_workload_wl-01'));
        expect(tester.getSize(wlRow).height, greaterThanOrEqualTo(48.0));
        await tester.tap(wlRow);
        await tester.pumpAndSettle();
        expect(selectedWorkloadId, 'wl-01');

        // Expand inline hash chain and verify full comparisonSha256.
        final hashToggle = find.byKey(
          const Key('xd10_handoff_hash_toggle'),
        );
        expect(tester.getSize(hashToggle).height, greaterThanOrEqualTo(48.0));
        expect(find.text(expected.comparisonSha256), findsNothing);
        await tester.tap(hashToggle);
        await tester.pumpAndSettle();
        expect(find.text(expected.comparisonSha256), findsOneWidget);

        // Non-dismissible honesty badges.
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: fromEnvelopeJsonPair detects manifest drift / regression and fails closed on tampered envelopeSha256 or forged honesty lock',
      (WidgetTester tester) async {
        const sessionId = 'sess-handoff-env';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-drift');

        final baseline = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildCompletedReceipt(planA, digestFill: 'a'),
          ],
        );
        final candidate = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildCompletedReceipt(planA, digestFill: 'b'),
          ],
        );

        final baseEnv = ComputeSessionAuditHandoffComparator.encodeEnvelope(
          baseline,
        );
        final candEnv = ComputeSessionAuditHandoffComparator.encodeEnvelope(
          candidate,
        );

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair(
              baselineEnvelopeJson: baseEnv.envelopeJson,
              candidateEnvelopeJson: candEnv.envelopeJson,
              expectedBaselineEnvelopeSha256: baseEnv.envelopeSha256,
              expectedCandidateEnvelopeSha256: candEnv.envelopeSha256,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_handoff_comparator_error_card')),
          findsNothing,
        );
        expect(find.text('存在回退或漂移'), findsOneWidget);
        expect(find.text('wl-drift'), findsOneWidget);

        // Wrong expectedBaselineEnvelopeSha256 -> fail closed.
        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair(
              baselineEnvelopeJson: baseEnv.envelopeJson,
              candidateEnvelopeJson: candEnv.envelopeJson,
              expectedBaselineEnvelopeSha256: '0' * 64,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_handoff_comparator_error_card')),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);

        // Forged honesty lock inside envelope JSON -> fail closed.
        final forgedMap =
            jsonDecode(candEnv.envelopeJson) as Map<String, dynamic>;
        forgedMap['directRtcAvailable'] = true;
        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair(
              baselineEnvelopeJson: baseEnv.envelopeJson,
              candidateEnvelopeJson: jsonEncode(forgedMap),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_handoff_comparator_error_card')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: fails closed on cross-session bundle mismatch and renders zero overflow at 360x800 narrow width',
      (WidgetTester tester) async {
        final plan1 = _buildPlan(sessionId: 'sess-1', workloadId: 'wl-1');
        final plan2 = _buildPlan(sessionId: 'sess-2', workloadId: 'wl-1');

        final b1 = ComputeSessionAuditBundleBuilder.build(
          sessionId: 'sess-1',
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildCompletedReceipt(plan1),
          ],
        );
        final b2 = ComputeSessionAuditBundleBuilder.build(
          sessionId: 'sess-2',
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildCompletedReceipt(plan2),
          ],
        );

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceAuditHandoffComparatorStrip(
              baseline: b1,
              candidate: b2,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_handoff_comparator_error_card')),
          findsOneWidget,
        );

        // Narrow 360x800 rendering with valid identical pair -> zero overflow.
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapApp(
            CrossDeviceAuditHandoffComparatorStrip(
              baseline: b1,
              candidate: b1,
            ),
            width: 360,
            height: 800,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('xd10_handoff_comparator_strip')),
          findsOneWidget,
        );
        expect(find.text('完全一致'), findsOneWidget);
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      },
    );
  });
}
