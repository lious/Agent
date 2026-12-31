import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/cross_device_multi_workload_scheduler_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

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

ComputeWorkloadPartitionPlan _makePlan(String workloadId) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-x51',
    localRole: ComputeSessionRole.coordinator,
    request: ComputeWorkloadPartitionRequest(
      workloadId: workloadId,
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
    peers: _peers(),
  );
}

ComputeWorkloadAssemblyReport _makeCompletedReport(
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
  return assembler.buildReport();
}

(
  ComputeSessionDiagnosticsFleetSummary,
  ComputeSessionFleetRemediationPlan,
) _buildFleetFixture() {
  final pHealthy = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-healthy',
    sequenceNumber: 6,
    emittedAtMs: 99500,
    snapshotDigest: 'aaaaaaaaaaaa11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-stale',
    sequenceNumber: 4,
    emittedAtMs: 70000,
    snapshotDigest: 'cccccccccccc11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final summary = ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-x51-fleet',
    peers: <ComputePeerDiagnosticsSummary>[pHealthy, pStale],
    acceptedEnvelopeCount: 6,
    rejectedEnvelopeCount: 1,
    receiverClosed: false,
    nowMs: 100000,
  );
  final plan =
      const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(summary);
  return (summary, plan);
}

Widget _buildAll4Strips() {
  final planA = _makePlan('wl-x51-a');
  final planB = _makePlan('wl-x51-b');
  final reportA = _makeCompletedReport(planA, digestFill: 'a');
  final reportB = _makeCompletedReport(planB, digestFill: 'b');
  final receiptA = ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: planA,
    assemblyReport: reportA,
  );
  final receiptB = ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: planB,
    assemblyReport: reportB,
  );
  final baseline = ComputeSessionAuditBundleBuilder.build(
    sessionId: 'sess-x51',
    finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receiptA],
  );
  final candidate = ComputeSessionAuditBundleBuilder.build(
    sessionId: 'sess-x51',
    finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
      receiptA,
      receiptB,
    ],
  );
  final (fleetSummary, remediationPlan) = _buildFleetFixture();

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CrossDeviceMultiWorkloadSchedulerStrip(
        sessionId: 'sess-x51',
        initialLocalRole: ComputeSessionRole.coordinator,
        workloads: const <ComputePrioritizedWorkloadSpec>[
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.high,
            submissionOrder: 0,
            request: ComputeWorkloadPartitionRequest(
              workloadId: 'wl-x51-a',
              kind: ComputeWorkloadKind.renderSegment,
              totalDurationUs: 2000000,
              targetChunkDurationUs: 1000000,
              minChunkDurationUs: 500000,
              maxChunks: 4,
            ),
          ),
        ],
        peers: _peers(),
      ),
      const SizedBox(height: 12),
      CrossDeviceExecutionFinalizerStrip(
        partitionPlan: planA,
        assemblyReport: reportA,
      ),
      const SizedBox(height: 12),
      CrossDeviceAuditHandoffComparatorStrip(
        baseline: baseline,
        candidate: candidate,
      ),
      const SizedBox(height: 12),
      CrossDeviceFleetDiagnosticsStrip(
        summary: fleetSummary,
        remediationPlan: remediationPlan,
        initiallyExpanded: true,
        initiallyRemediationExpanded: true,
      ),
    ],
  );
}

Widget _wrapWithScope({
  required Widget child,
  WorkbenchLocaleStore? controller,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  Size surfaceSize = const Size(1280, 800),
}) {
  final palette = EditingBayPalette.resolve(skinMode: skinMode, accentPreset: EditingBayAccentPreset.iceBlue);
  Widget body = MediaQuery(
    data: MediaQueryData(size: surfaceSize),
    child: Scaffold(
      backgroundColor: Color(palette.canvas),
      body: SingleChildScrollView(child: child),
    ),
  );
  if (controller != null) {
    body = MediaQuery(
      data: MediaQueryData(size: surfaceSize),
      child: WorkbenchLocaleHost(
        store: controller,
        builder: (BuildContext context) {
          return Scaffold(
            backgroundColor: Color(palette.canvas),
            body: SingleChildScrollView(child: child),
          );
        },
      ),
    );
  }
  return MaterialApp(
    theme: EditingBayTokens.themeDataFor(skinMode: skinMode),
    home: body,
  );
}

List<String> _collectVisibleText(WidgetTester tester) {
  final out = <String>[];
  for (final t in tester.widgetList<Text>(find.byType(Text))) {
    final s = t.data;
    if (s != null && s.trim().isNotEmpty) {
      out.add(s);
    }
  }
  return out;
}

void main() {
  group('Slice X51: Final 4 Cross-Device Strips 5-Locale & RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy and preserves public Keys',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapWithScope(child: _buildAll4Strips()));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('跨端多作业优先级与全局槽位调度'),
          findsOneWidget,
        );
        expect(find.textContaining('跨端分片交付门禁'), findsOneWidget);
        expect(find.text('同会话审计交接对比'), findsOneWidget);
        expect(find.text('多端诊断车队摘要'), findsOneWidget);
        expect(
          find.byKey(CrossDeviceAuditHandoffComparatorStrip.statusBadgeKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.stripKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 strips with zero CJK in English/Spanish/Arabic display layer',
      (WidgetTester tester) async {
        final controller = WorkbenchLocaleStore(
          initial: StudioUiLocale.zhHans,
        );
        await tester.pumpWidget(
          _wrapWithScope(controller: controller, child: _buildAll4Strips()),
        );
        await tester.pumpAndSettle();

        for (final locale in <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          controller.selectLocale(locale);
          await tester.pumpAndSettle();
          final texts = _collectVisibleText(tester);
          expect(texts, isNotEmpty);
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final cjkLeaks = texts
                .where((t) => _cjkPattern.hasMatch(t))
                .toList();
            expect(
              cjkLeaks,
              isEmpty,
              reason: 'CJK leaked in $locale: ${cjkLeaks.take(8).toList()}',
            );
          }
        }
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while forcing 4 technical LTR guards',
      (WidgetTester tester) async {
        final controller = WorkbenchLocaleStore(
          initial: StudioUiLocale.ar,
        );
        await tester.pumpWidget(
          _wrapWithScope(controller: controller, child: _buildAll4Strips()),
        );
        await tester.pumpAndSettle();

        final outerDir = tester.widget<Directionality>(
          find
              .ancestor(
                of: find.byType(CrossDeviceMultiWorkloadSchedulerStrip),
                matching: find.byType(Directionality),
              )
              .first,
        );
        expect(outerDir.textDirection, TextDirection.rtl);

        for (final keyName in const <String>[
          'x51_scheduler_technical_ltr',
          'x51_finalizer_technical_ltr',
          'x51_comparator_technical_ltr',
          'x51_fleet_technical_ltr',
        ]) {
          final finder = find.byKey(Key(keyName));
          expect(finder, findsOneWidget, reason: 'Missing LTR guard $keyName');
          final dir = tester.widget<Directionality>(finder);
          expect(
            dir.textDirection,
            TextDirection.ltr,
            reason: '$keyName must force TextDirection.ltr',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (WidgetTester tester) async {
        final controller = WorkbenchLocaleStore(
          initial: StudioUiLocale.ar,
        );
        for (final skin in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              _wrapWithScope(
                controller: controller,
                skinMode: skin,
                surfaceSize: size,
                child: _buildAll4Strips(),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or exception in $skin @ $size',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'T5: Fail-Closed error state localizes cleanly in English with zero CJK leakage',
      (WidgetTester tester) async {
        final controller = WorkbenchLocaleStore(
          initial: StudioUiLocale.en,
        );
        await tester.pumpWidget(
          _wrapWithScope(
            controller: controller,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                CrossDeviceMultiWorkloadSchedulerStrip(
                  sessionId: '',
                  initialLocalRole: ComputeSessionRole.coordinator,
                  workloads: const <ComputePrioritizedWorkloadSpec>[],
                  peers: const <ComputePeerCapabilityProfile>[],
                ),
                const SizedBox(height: 8),
                const CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair(
                  baselineEnvelopeJson: '{"invalid": true}',
                  candidateEnvelopeJson: '{"invalid": true}',
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final texts = _collectVisibleText(tester);
        expect(texts, isNotEmpty);
        final cjkLeaks = texts.where((t) => _cjkPattern.hasMatch(t)).toList();
        expect(
          cjkLeaks,
          isEmpty,
          reason: 'Fail-Closed English state leaked CJK: $cjkLeaks',
        );
      },
    );

    test(
      'T6: Web-safe, commercial redlines & zero CJK code lines hold across all 4 X51 strips + i18n helper',
      () {
        final helperFile = File('lib/cross_device_final_4strips_i18n.dart');
        expect(helperFile.existsSync(), isTrue);

        const stripPaths = <String>[
          'lib/cross_device_multi_workload_scheduler_strip.dart',
          'lib/cross_device_execution_finalizer_strip.dart',
          'lib/cross_device_audit_handoff_comparator_strip.dart',
          'lib/cross_device_fleet_diagnostics_strip.dart',
        ];
        final forbidden = <String>[
          "dart:io",
          "dart:ffi",
          "dart:html",
          "package:flutter/material.dart",
          "package:studio_sdk/studio_sdk.dart",
          "DateTime.now",
          "Timer.",
          "showDialog",
          "AlertDialog",
          "SimpleDialog",
          "showModalBottomSheet",
          "Color(0x",
          "剪映式",
        ];

        for (final path in <String>[
          ...stripPaths,
          'lib/cross_device_final_4strips_i18n.dart',
        ]) {
          final src = File(path).readAsStringSync();
          for (final token in forbidden) {
            expect(
              src.contains(token),
              isFalse,
              reason: '$path must not contain $token',
            );
          }
        }

        for (final path in stripPaths) {
          final nonCommentCjk = File(path)
              .readAsLinesSync()
              .where(
                (l) => !l.trim().startsWith('//') && _cjkPattern.hasMatch(l),
              )
              .toList();
          expect(
            nonCommentCjk,
            isEmpty,
            reason:
                '$path still has hardcoded CJK lines: ${nonCommentCjk.take(5).toList()}',
          );
        }
      },
    );
  });
}
