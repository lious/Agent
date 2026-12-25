import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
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

  ComputeWorkloadPartitionPlan buildPlan({
    String sessionId = 'sess-x19',
    String workloadId = 'wl-x19',
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      peers: const [peerA, peerB],
      request: ComputeWorkloadPartitionRequest(
        workloadId: workloadId,
        kind: ComputeWorkloadKind.proxyTranscode,
        totalDurationUs: 6000000,
        targetChunkDurationUs: 2000000,
        minChunkDurationUs: 1000000,
      ),
    );
  }

  ComputeWorkloadAssemblyReport buildAllRemoteReadyReport(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    assembler.recordChunkSuccess(
      jobId: plan.chunks[0].jobId,
      startUs: plan.chunks[0].startUs,
      endUs: plan.chunks[0].endUs,
      artifactDigest: 'sha256:x19-c0-peer-a',
      producedByPeerId: 'peer-a',
    );
    assembler.recordChunkSuccess(
      jobId: plan.chunks[1].jobId,
      startUs: plan.chunks[1].startUs,
      endUs: plan.chunks[1].endUs,
      artifactDigest: 'sha256:x19-c1-peer-b',
      producedByPeerId: 'peer-b',
    );
    assembler.recordChunkSuccess(
      jobId: plan.chunks[2].jobId,
      startUs: plan.chunks[2].startUs,
      endUs: plan.chunks[2].endUs,
      artifactDigest: 'sha256:x19-c2-peer-a',
      producedByPeerId: 'peer-a',
    );
    return assembler.buildReport();
  }

  (ComputeWorkloadAssemblyReport, ComputeChunkRetryPlan) buildRetryablePartial(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    assembler.recordChunkSuccess(
      jobId: plan.chunks[0].jobId,
      startUs: plan.chunks[0].startUs,
      endUs: plan.chunks[0].endUs,
      artifactDigest: 'sha256:x19-partial-c0',
      producedByPeerId: 'peer-a',
    );
    assembler.recordChunkFailure(
      jobId: plan.chunks[1].jobId,
      failureReason: 'PEER_TIMEOUT',
      failedPeerId: 'peer-b',
    );
    final report = assembler.buildReport();
    final retryPlan = ComputeChunkRetryOrchestrator.planRetries(
      partitionPlan: plan,
      assemblyReport: report,
      localRole: ComputeSessionRole.coordinator,
      availablePeers: const [peerA, peerB],
      policy: const ComputeChunkRetryPolicy(
        maxAttemptsPerChunk: 3,
        fallbackToLocalOnExhausted: true,
      ),
    );
    return (report, retryPlan);
  }

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        backgroundColor: const Color(EditingBayTokens.canvas),
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  group('CrossDeviceExecutionFinalizerStrip (Slice X19 TDD)', () {
    testWidgets(
      'T1: preserves all 7 legacy Keys, renders 4 gate states + Fail-Closed status badge, 3 honesty badges, and stays strictly read-only',
      (tester) async {
        final plan = buildPlan();
        final readyReport = buildAllRemoteReadyReport(plan);

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: readyReport,
            ),
          ),
        );

        expect(find.byKey(const Key('xd10_finalizer_status_badge')), findsOneWidget);
        expect(find.textContaining('可提交交付'), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_manifest_sha256')), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_filter_all')), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_filter_remote')), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_filter_local')), findsOneWidget);
        expect(find.textContaining('directRtcAvailable = false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxOnly = true'), findsOneWidget);
        expect(
          find.textContaining('sixPlatformHardwareVerified = false'),
          findsOneWidget,
        );
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);

        final (partialReport, retryPlan) = buildRetryablePartial(plan);
        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: partialReport,
              retryPlan: retryPlan,
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_finalizer_status_badge')), findsOneWidget);
        expect(find.textContaining('可重试部分完成'), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_blocking_reasons')), findsOneWidget);

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: partialReport,
            ),
          ),
        );
        expect(find.textContaining('阻断需介入'), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_blocking_reasons')), findsOneWidget);

        final mismatchedPlan = buildPlan(sessionId: 'sess-other');
        final mismatchedReport = ComputeWorkloadChunkAssembler.fromPlan(
          mismatchedPlan,
        ).buildReport();
        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: mismatchedReport,
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_finalizer_error_card')), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_status_badge')), findsOneWidget);
        expect(find.textContaining('校验阻断'), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_copy_summary')), findsNothing);
        expect(find.byKey(const Key('xd10_finalizer_copied_badge')), findsNothing);
      },
    );

    testWidgets(
      'T2: highlighted accent/onAccent filter chips with Semantics(selected) and inline empty state on zero-match filter',
      (tester) async {
        final plan = buildPlan();
        final report = buildAllRemoteReadyReport(plan);

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: report,
            ),
          ),
        );

        expect(find.text('全部分片 (3)'), findsOneWidget);
        expect(find.text('远端节点 (3)'), findsOneWidget);
        expect(find.text('本地回退 (0)'), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_filter_empty')), findsNothing);

        final allSemantics = tester.widget<Semantics>(
          find.ancestor(
            of: find.byKey(const Key('xd10_finalizer_filter_all')),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.button == true,
            ),
          ).first,
        );
        expect(allSemantics.properties.selected, isTrue);

        await tester.tap(find.byKey(const Key('xd10_finalizer_filter_local')));
        await tester.pump();

        final localSemantics = tester.widget<Semantics>(
          find.ancestor(
            of: find.byKey(const Key('xd10_finalizer_filter_local')),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.button == true,
            ),
          ).first,
        );
        expect(localSemantics.properties.selected, isTrue);
        expect(find.byKey(const Key('xd10_finalizer_filter_empty')), findsOneWidget);
        expect(find.textContaining('当前筛选条件下暂无分片回执'), findsOneWidget);

        await tester.tap(find.byKey(const Key('xd10_finalizer_filter_all')));
        await tester.pump();
        expect(find.byKey(const Key('xd10_finalizer_filter_empty')), findsNothing);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap clipboard copy, 2-way auto-reset (filter switch & didUpdateWidget), and Fail-Closed hiding',
      (tester) async {
        final plan = buildPlan();
        final report = buildAllRemoteReadyReport(plan);
        final receipt = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: report,
        );

        expect(
          CrossDeviceExecutionFinalizerStrip.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
            'i023Closed=false',
            'physicalDeviceVerified=false',
          ]),
        );

        final summary1 = CrossDeviceExecutionFinalizerStrip
            .buildDeterministicFinalizationSummary(receipt);
        final summary2 = CrossDeviceExecutionFinalizerStrip
            .buildDeterministicFinalizationSummary(receipt);
        expect(summary1, equals(summary2));
        expect(
          summary1,
          contains('schema=studio.computeWorkloadFinalizationReceipt.v1'),
        );
        expect(summary1, contains('workloadId=${receipt.workloadId}'));
        expect(summary1, contains('manifestSha256=${receipt.manifestSha256}'));
        for (final lock
            in CrossDeviceExecutionFinalizerStrip.permanentHonestyLocks) {
          expect(summary1, contains(lock));
        }

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<Object?, Object?>;
            copiedText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan,
              assemblyReport: report,
            ),
          ),
        );

        expect(find.byKey(const Key('xd10_finalizer_copy_summary')), findsOneWidget);
        expect(find.byKey(const Key('xd10_finalizer_copied_badge')), findsNothing);

        await tester.tap(find.byKey(const Key('xd10_finalizer_copy_summary')));
        await tester.pump();

        expect(copiedText, equals(summary1));
        expect(find.byKey(const Key('xd10_finalizer_copied_badge')), findsOneWidget);

        // Route 1 auto-reset: switching filter chip clears copied badge without Timer.
        await tester.tap(find.byKey(const Key('xd10_finalizer_filter_remote')));
        await tester.pump();
        expect(find.byKey(const Key('xd10_finalizer_copied_badge')), findsNothing);

        // Copy again, then test Route 2 auto-reset: didUpdateWidget.
        await tester.tap(find.byKey(const Key('xd10_finalizer_copy_summary')));
        await tester.pump();
        expect(find.byKey(const Key('xd10_finalizer_copied_badge')), findsOneWidget);

        final plan2 = buildPlan(workloadId: 'wl-x19-v2');
        final report2 = buildAllRemoteReadyReport(plan2);
        await tester.pumpWidget(
          wrap(
            CrossDeviceExecutionFinalizerStrip(
              partitionPlan: plan2,
              assemblyReport: report2,
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_finalizer_copied_badge')), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 1280x800, 390x844, 844x390 and >=48x48dp touch targets',
      (tester) async {
        final plan = buildPlan();
        final report = buildAllRemoteReadyReport(plan);
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final size in viewports) {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            wrap(
              CrossDeviceExecutionFinalizerStrip(
                partitionPlan: plan,
                assemblyReport: report,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          for (final key in const <Key>[
            Key('xd10_finalizer_filter_all'),
            Key('xd10_finalizer_filter_remote'),
            Key('xd10_finalizer_filter_local'),
            Key('xd10_finalizer_copy_summary'),
          ]) {
            final target = tester.getSize(find.byKey(key));
            expect(target.width, greaterThanOrEqualTo(48));
            expect(target.height, greaterThanOrEqualTo(48));
          }
        }
      },
    );

    test(
      'T5: static Web-safe and UI redline guard on cross_device_execution_finalizer_strip.dart',
      () {
        final source = File(
          'lib/cross_device_execution_finalizer_strip.dart',
        ).readAsStringSync();
        final codeOnly = source
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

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
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found: $forbidden',
          );
        }

        for (final lock
            in CrossDeviceExecutionFinalizerStrip.permanentHonestyLocks) {
          expect(source, contains(lock));
        }
      },
    );
  });
}
