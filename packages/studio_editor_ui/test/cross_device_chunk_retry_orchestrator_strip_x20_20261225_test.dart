import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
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

ComputeWorkloadPartitionPlan _makePlan({String sessionId = 'sess-x20'}) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-x20',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 30000000,
      targetChunkDurationUs: 10000000,
      minChunkDurationUs: 1000000,
      maxChunks: 16,
    ),
    peers: _peers(),
  );
}

ComputeWorkloadAssemblyReport _makeReport({
  required ComputeWorkloadPartitionPlan plan,
  bool failChunk1 = true,
  bool failChunk2 = false,
  int chunk2Failures = 1,
}) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final c0 = plan.chunks[0];
  assembler.recordChunkSuccess(
    jobId: c0.jobId,
    startUs: c0.startUs,
    endUs: c0.endUs,
    artifactDigest: 'sha256-c0',
    producedByPeerId: 'peer-a',
  );
  if (failChunk1) {
    assembler.recordChunkFailure(
      jobId: plan.chunks[1].jobId,
      failureReason: 'NODE_DISCONNECTED',
      failedPeerId: 'peer-a',
    );
  }
  if (failChunk2) {
    for (var i = 0; i < chunk2Failures; i++) {
      assembler.recordChunkFailure(
        jobId: plan.chunks[2].jobId,
        failureReason: 'ENCODE_TIMEOUT',
        failedPeerId: i.isEven ? 'peer-a' : 'peer-b',
      );
    }
  }
  return assembler.buildReport();
}

Widget _wrapStrip({
  required ComputeWorkloadPartitionPlan plan,
  required ComputeWorkloadAssemblyReport report,
  ComputeChunkRetryPolicy initialPolicy = const ComputeChunkRetryPolicy(),
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CrossDeviceChunkRetryOrchestratorStrip(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: _peers(),
          initialPolicy: initialPolicy,
        ),
      ),
    ),
  );
}

void main() {
  group('CrossDeviceChunkRetryOrchestratorStrip (Slice X20 TDD)', () {
    testWidgets(
      'T1: preserves 6 legacy Keys, renders 4-state statusBadgeKey, Semantics(selected) policy buttons & Fail-Closed hides copy controls',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plan = _makePlan();

        // State 1: 已排期重试
        final retryReport = _makeReport(plan: plan, failChunk1: true);
        await tester.pumpWidget(_wrapStrip(plan: plan, report: retryReport));

        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.honestyBannerKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.toggleExcludeFailedKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.toggleLocalFallbackKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.increaseAttemptsKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.statusBadgeKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceChunkRetryOrchestratorStrip.statusBadgeKey),
            matching: find.text('已排期重试'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey), findsOneWidget);

        // Policy button Semantics(selected)
        final excludeSemanticsWidget = tester.widget<Semantics>(
          find.byKey(CrossDeviceChunkRetryOrchestratorStrip.toggleExcludeFailedKey),
        );
        expect(excludeSemanticsWidget.properties.button, isTrue);
        expect(excludeSemanticsWidget.properties.selected, isTrue);

        // State 2: 存在永久阻断 (maxAttemptsPerChunk 3 -> 2 -> 1)
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey));
        await tester.pump();
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceChunkRetryOrchestratorStrip.statusBadgeKey),
            matching: find.text('存在永久阻断'),
          ),
          findsOneWidget,
        );

        // State 3: 无待重试分片
        final idleReport = _makeReport(plan: plan, failChunk1: false);
        await tester.pumpWidget(_wrapStrip(plan: plan, report: idleReport));
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceChunkRetryOrchestratorStrip.statusBadgeKey),
            matching: find.text('无待重试分片'),
          ),
          findsOneWidget,
        );

        // State 4: Fail-Closed 校验阻断 (hides filter chips, copy button & copied badge)
        final planB = _makePlan(sessionId: 'sess-other');
        final reportB = _makeReport(plan: planB, failChunk1: true);
        await tester.pumpWidget(_wrapStrip(plan: plan, report: reportB));
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.failClosedBlockKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceChunkRetryOrchestratorStrip.statusBadgeKey),
            matching: find.text('校验阻断'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey), findsNothing);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterAllKey), findsNothing);
      },
    );

    testWidgets(
      'T2: 3-state reassignment filter chips (all/reassigned/local) with live counts & inline empty state',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plan = _makePlan();
        // Mixed: with maxAttemptsPerChunk=2 & fallbackToLocalOnExhausted=true,
        // chunk 1 (1 failure on peer-a) is reassigned to peer-b, while
        // chunk 2 (2 failures = exhausted) escalates to localFallback.
        final mixedReport = _makeReport(
          plan: plan,
          failChunk1: true,
          failChunk2: true,
          chunk2Failures: 2,
        );
        const mixedPolicy = ComputeChunkRetryPolicy(
          maxAttemptsPerChunk: 2,
          excludeFailedPeers: true,
          fallbackToLocalOnExhausted: true,
        );
        await tester.pumpWidget(
          _wrapStrip(plan: plan, report: mixedReport, initialPolicy: mixedPolicy),
        );

        expect(find.text('全部重排 (2)'), findsOneWidget);
        expect(find.text('远端改派 (1)'), findsOneWidget);
        expect(find.text('本地兜底 (1)'), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterEmptyKey), findsNothing);

        // Filter: reassigned only
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterReassignedKey));
        await tester.pump();
        expect(find.textContaining(plan.chunks[1].jobId), findsOneWidget);
        expect(find.textContaining(plan.chunks[2].jobId), findsNothing);

        // Filter: local fallback only
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterLocalKey));
        await tester.pump();
        expect(find.textContaining(plan.chunks[1].jobId), findsNothing);
        expect(find.textContaining(plan.chunks[2].jobId), findsOneWidget);

        // Zero local fallback scenario -> inline empty state
        final reassignedOnlyReport = _makeReport(plan: plan, failChunk1: true, failChunk2: false);
        await tester.pumpWidget(_wrapStrip(plan: plan, report: reassignedOnlyReport));
        expect(find.text('全部重排 (1)'), findsOneWidget);
        expect(find.text('远端改派 (1)'), findsOneWidget);
        expect(find.text('本地兜底 (0)'), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterEmptyKey), findsOneWidget);

        // Switch back to all -> recovers assignment list
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterAllKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterEmptyKey), findsNothing);
        expect(find.textContaining(plan.chunks[1].jobId), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock retry summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final copiedTexts = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedTexts.add(args['text'] as String);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final plan = _makePlan();
        final report = _makeReport(plan: plan, failChunk1: true);
        final retryPlan = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: _peers(),
        );

        final summaryA = CrossDeviceChunkRetryOrchestratorStrip.buildDeterministicRetryPlanSummary(retryPlan);
        final summaryB = CrossDeviceChunkRetryOrchestratorStrip.buildDeterministicRetryPlanSummary(retryPlan);
        expect(summaryA, equals(summaryB));
        expect(summaryA, contains('schema=studio.computeChunkRetryPlan.v1'));
        expect(summaryA, contains('sessionId=sess-x20'));
        expect(summaryA, contains('workloadId=wl-x20'));
        for (final lock in CrossDeviceChunkRetryOrchestratorStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }

        await tester.pumpWidget(_wrapStrip(plan: plan, report: report));
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);

        // Tap copy -> clipboard receives deterministic summary, copied badge appears
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey));
        await tester.pump();
        expect(copiedTexts, hasLength(1));
        expect(copiedTexts.last, equals(summaryA));
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsOneWidget);

        // Route 1: toggle excludeFailedPeers resets copied badge
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.toggleExcludeFailedKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);

        // Re-copy -> Route 2: toggle fallbackToLocalOnExhausted resets copied badge
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.toggleLocalFallbackKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);

        // Re-copy -> Route 3: increaseAttempts resets copied badge
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.increaseAttemptsKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);

        // Re-copy -> Route 4: switch filter chip resets copied badge
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.filterReassignedKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);

        // Re-copy -> Route 5: didUpdateWidget with updated report resets copied badge
        await tester.tap(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsOneWidget);
        final report2 = _makeReport(plan: plan, failChunk1: true, failChunk2: true);
        await tester.pumpWidget(_wrapStrip(plan: plan, report: report2));
        expect(find.byKey(CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 1280x800, 390x844, 844x390 and >=48x48dp touch targets on all 8 interactive controls',
      (WidgetTester tester) async {
        final plan = _makePlan();
        final report = _makeReport(
          plan: plan,
          failChunk1: true,
          failChunk2: true,
          chunk2Failures: 2,
        );

        final interactiveKeys = <Key>[
          CrossDeviceChunkRetryOrchestratorStrip.toggleExcludeFailedKey,
          CrossDeviceChunkRetryOrchestratorStrip.toggleLocalFallbackKey,
          CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey,
          CrossDeviceChunkRetryOrchestratorStrip.increaseAttemptsKey,
          CrossDeviceChunkRetryOrchestratorStrip.filterAllKey,
          CrossDeviceChunkRetryOrchestratorStrip.filterReassignedKey,
          CrossDeviceChunkRetryOrchestratorStrip.filterLocalKey,
          CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey,
        ];

        for (final viewport in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapStrip(plan: plan, report: report));
          expect(tester.takeException(), isNull);

          for (final key in interactiveKeys) {
            final size = tester.getSize(find.byKey(key));
            expect(size.width, greaterThanOrEqualTo(48), reason: '$key width @ $viewport');
            expect(size.height, greaterThanOrEqualTo(48), reason: '$key height @ $viewport');
          }
        }
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/cross_device_chunk_retry_orchestrator_strip.dart',
      () {
        final file = File('lib/cross_device_chunk_retry_orchestrator_strip.dart');
        expect(file.existsSync(), isTrue);
        final raw = file.readAsStringSync();
        final stripped = raw
            .replaceAll(RegExp(r'///.*'), '')
            .replaceAll(RegExp(r'//.*'), '')
            .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');

        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(stripped, isNot(contains(forbidden)), reason: 'Forbidden token: $forbidden');
        }
        expect(RegExp(r'\bDialog\b').hasMatch(stripped), isFalse);

        expect(
          CrossDeviceChunkRetryOrchestratorStrip.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
            'i023Closed=false',
            'physicalDeviceVerified=false',
          ]),
        );
      },
    );
  });
}
