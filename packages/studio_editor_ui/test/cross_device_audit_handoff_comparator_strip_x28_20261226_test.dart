import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SizedBox(
        width: width,
        height: height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  group('Slice X28: CrossDeviceAuditHandoffComparatorStrip CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state liveRegion statusBadgeKey & Fail-Closed hides copy on error card',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          const sessionId = 'sess-x28-t1';
          final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-a');
          final planB = _buildPlan(sessionId: sessionId, workloadId: 'wl-b');

          final partialBundle = ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
              _buildPartialReceipt(planA),
            ],
          );
          final progressedBundle = ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
              _buildCompletedReceipt(planA),
              _buildCompletedReceipt(planB, digestFill: 'b'),
            ],
          );
          final driftBundle = ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
              _buildCompletedReceipt(planA, digestFill: 'c'),
              _buildCompletedReceipt(planB, digestFill: 'b'),
            ],
          );

          // State 1: monotonic-safe progression
          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: partialBundle,
                candidate: progressedBundle,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('xd10_handoff_comparator_strip')),
            findsOneWidget,
          );
          final badge1 = find.byKey(
            CrossDeviceAuditHandoffComparatorStrip.statusBadgeKey,
          );
          expect(badge1, findsOneWidget);
          expect(
            find.descendant(of: badge1, matching: find.text('状态：单调安全推进')),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(badge1).flagsCollection.isLiveRegion,
            isTrue,
          );
          expect(
            find.byKey(CrossDeviceAuditHandoffComparatorStrip.copySummaryKey),
            findsOneWidget,
          );

          // State 2: identical
          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: progressedBundle,
                candidate: progressedBundle,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final badge2 = find.byKey(
            CrossDeviceAuditHandoffComparatorStrip.statusBadgeKey,
          );
          expect(
            find.descendant(of: badge2, matching: find.text('状态：完全一致')),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(badge2).flagsCollection.isLiveRegion,
            isTrue,
          );

          // State 3: regression / manifest drift
          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: progressedBundle,
                candidate: driftBundle,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final badge3 = find.byKey(
            CrossDeviceAuditHandoffComparatorStrip.statusBadgeKey,
          );
          expect(
            find.descendant(of: badge3, matching: find.text('状态：存在回退或漂移')),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(badge3).flagsCollection.isLiveRegion,
            isTrue,
          );

          // State 4: Fail-Closed error card hides copySummaryKey
          final otherSessionBundle = ComputeSessionAuditBundleBuilder.build(
            sessionId: 'sess-x28-other',
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
              _buildCompletedReceipt(
                _buildPlan(sessionId: 'sess-x28-other', workloadId: 'wl-x'),
              ),
            ],
          );
          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: progressedBundle,
                candidate: otherSessionBundle,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('xd10_handoff_comparator_error_card')),
            findsOneWidget,
          );
          final badge4 = find.byKey(
            CrossDeviceAuditHandoffComparatorStrip.statusBadgeKey,
          );
          expect(badge4, findsOneWidget);
          expect(
            find.descendant(of: badge4, matching: find.text('状态：校验阻断')),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(badge4).flagsCollection.isLiveRegion,
            isTrue,
          );
          expect(
            find.byKey(CrossDeviceAuditHandoffComparatorStrip.copySummaryKey),
            findsNothing,
          );
          expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
          expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
          expect(find.text('未完成六端真机验收'), findsOneWidget);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected) on chips/toggle/rows and renders filterEmptyKey',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final handle = tester.ensureSemantics();
        try {
          const sessionId = 'sess-x28-t2';
          final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-1');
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
            ],
          );

          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: baseline,
                candidate: candidate,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final allChip = find.byKey(const Key('xd10_handoff_filter_all'));
          final regressedChip = find.byKey(
            const Key('xd10_handoff_filter_regressed'),
          );
          final hashToggle = find.byKey(const Key('xd10_handoff_hash_toggle'));
          final rowFinder = find.byKey(const Key('xd10_handoff_workload_wl-1'));

          final allSem = tester.getSemantics(allChip).flagsCollection;
          expect(allSem.isButton, isTrue);
          expect(allSem.isSelected, Tristate.isTrue);

          final regSemBefore = tester
              .getSemantics(regressedChip)
              .flagsCollection;
          expect(regSemBefore.isButton, isTrue);
          expect(regSemBefore.isSelected, Tristate.isFalse);

          final toggleSemBefore = tester
              .getSemantics(hashToggle)
              .flagsCollection;
          expect(toggleSemBefore.isButton, isTrue);
          expect(toggleSemBefore.isSelected, Tristate.isFalse);

          expect(tester.getSemantics(rowFinder).flagsCollection.isButton, isTrue);

          await tester.tap(hashToggle);
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(hashToggle).flagsCollection.isSelected,
            Tristate.isTrue,
          );

          await tester.tap(regressedChip);
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(regressedChip).flagsCollection.isSelected,
            Tristate.isTrue,
          );
          expect(
            tester.getSemantics(allChip).flagsCollection.isSelected,
            Tristate.isFalse,
          );
          expect(
            find.byKey(CrossDeviceAuditHandoffComparatorStrip.filterEmptyKey),
            findsOneWidget,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, one-tap clipboard copy & 4-route timer-free auto-reset',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                clipboardText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final handle = tester.ensureSemantics();
        try {
          const sessionId = 'sess-x28-t3';
          final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-sum');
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
            ],
          );
          final expectedComparison =
              ComputeSessionAuditHandoffComparator.compare(
                baseline: baseline,
                candidate: candidate,
              );

          final s1 =
              CrossDeviceAuditHandoffComparatorStrip.buildDeterministicComparisonSummary(
                expectedComparison,
              );
          final s2 =
              CrossDeviceAuditHandoffComparatorStrip.buildDeterministicComparisonSummary(
                expectedComparison,
              );
          expect(s1, s2);
          expect(s1, contains(sessionId));
          expect(s1, contains(expectedComparison.comparisonSha256));
          for (final lock
              in CrossDeviceAuditHandoffComparatorStrip.permanentHonestyLocks) {
            expect(s1, contains(lock));
          }

          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: baseline,
                candidate: candidate,
                onSelectWorkload: (_) {},
              ),
              width: 1200,
              height: 850,
            ),
          );
          await tester.pumpAndSettle();

          final copyBtn = find.byKey(
            CrossDeviceAuditHandoffComparatorStrip.copySummaryKey,
          );
          final copiedBadge = find.byKey(
            CrossDeviceAuditHandoffComparatorStrip.copiedBadgeKey,
          );
          expect(copiedBadge, findsNothing);

          await tester.tap(copyBtn);
          await tester.pumpAndSettle();
          expect(clipboardText, s1);
          expect(copiedBadge, findsOneWidget);
          expect(
            tester.getSemantics(copiedBadge).flagsCollection.isLiveRegion,
            isTrue,
          );

          // Route 1: filter chip change resets copiedBadgeKey
          await tester.tap(
            find.byKey(const Key('xd10_handoff_filter_progressed')),
          );
          await tester.pumpAndSettle();
          expect(copiedBadge, findsNothing);

          // Route 2: hash toggle resets copiedBadgeKey
          await tester.tap(copyBtn);
          await tester.pumpAndSettle();
          expect(copiedBadge, findsOneWidget);
          await tester.tap(find.byKey(const Key('xd10_handoff_hash_toggle')));
          await tester.pumpAndSettle();
          expect(copiedBadge, findsNothing);

          // Route 3: workload row tap resets copiedBadgeKey
          await tester.tap(copyBtn);
          await tester.pumpAndSettle();
          expect(copiedBadge, findsOneWidget);
          final rowFinder = find.byKey(
            const Key('xd10_handoff_workload_wl-sum'),
          );
          await tester.ensureVisible(rowFinder);
          await tester.pumpAndSettle();
          await tester.tap(rowFinder);
          await tester.pumpAndSettle();
          expect(copiedBadge, findsNothing);

          // Route 4: didUpdateWidget resets copiedBadgeKey
          await tester.ensureVisible(copyBtn);
          await tester.pumpAndSettle();
          await tester.tap(copyBtn);
          await tester.pumpAndSettle();
          expect(copiedBadge, findsOneWidget);

          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: candidate,
                candidate: candidate,
                onSelectWorkload: (_) {},
              ),
              width: 1200,
              height: 850,
            ),
          );
          await tester.pumpAndSettle();
          expect(copiedBadge, findsNothing);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        const sessionId = 'sess-x28-t4';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-vp');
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
          ],
        );

        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapApp(
              CrossDeviceAuditHandoffComparatorStrip(
                baseline: baseline,
                candidate: candidate,
              ),
              width: size.width,
              height: size.height,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            CrossDeviceAuditHandoffComparatorStrip.copySummaryKey,
            const Key('xd10_handoff_hash_toggle'),
            const Key('xd10_handoff_filter_all'),
            const Key('xd10_handoff_filter_progressed'),
            const Key('xd10_handoff_filter_regressed'),
            const Key('xd10_handoff_filter_drift'),
            const Key('xd10_handoff_filter_added_removed'),
            const Key('xd10_handoff_workload_wl-vp'),
          ]) {
            final sz = tester.getSize(find.byKey(key));
            expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test(
      'T5: static Web-safe, redline & 5 permanentHonestyLocks guard',
      () {
        expect(
          CrossDeviceAuditHandoffComparatorStrip.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
            'physicalDeviceVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final src = File(
          'lib/cross_device_audit_handoff_comparator_strip.dart',
        ).readAsStringSync();

        for (final forbidden in <RegExp>[
          RegExp(r'dart:io'),
          RegExp(r'dart:ffi'),
          RegExp(r'dart:isolate'),
          RegExp(r'dart:html'),
          RegExp(r'package:flutter/material\.dart'),
          RegExp(r'package:studio_sdk/studio_sdk\.dart'),
          RegExp(r'Color\(0x'),
          RegExp(r'showDialog'),
          RegExp(r'AlertDialog'),
          RegExp(r'SimpleDialog'),
          RegExp(r'\bDialog\b'),
          RegExp(r'showModalBottomSheet'),
          RegExp(r'DateTime\.now'),
          RegExp(r'Timer\.'),
        ]) {
          expect(src, isNot(matches(forbidden)));
        }
      },
    );
  });
}
