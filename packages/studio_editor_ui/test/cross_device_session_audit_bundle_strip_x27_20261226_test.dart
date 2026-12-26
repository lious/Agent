import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_session_audit_bundle_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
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

ComputeWorkloadFinalizationReceipt _buildInProgressReceipt(
  ComputeWorkloadPartitionPlan plan,
) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final first = plan.chunks.first;
  assembler.recordChunkSuccess(
    jobId: first.jobId,
    startUs: first.startUs,
    endUs: first.endUs,
    artifactDigest: 'b' * 64,
    producedByPeerId: first.decision.selectedPeerId,
    executedViaLocalFallback:
        first.decision.executionMode == ComputeExecutionMode.localFallback,
  );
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

Widget _wrapViewport(Widget child, {required Size size}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  group('Slice X27: CrossDeviceSessionAuditBundleStrip CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state liveRegion statusBadgeKey & Fail-Closed hides copy on error card',
      (WidgetTester tester) async {
        const sessionId = 'sess-x27-t1';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-a');
        final planB = _buildPlan(sessionId: sessionId, workloadId: 'wl-b');

        // 1) allReadyToCommit
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: sessionId,
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                _buildCompletedReceipt(planA),
              ],
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('xd10_audit_bundle_strip')), findsOneWidget);
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：全部可提交'), findsOneWidget);
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copySummaryKey),
          findsOneWidget,
        );

        final badgeSemantics = tester.getSemantics(
          find.byKey(CrossDeviceSessionAuditBundleStrip.statusBadgeKey),
        );
        expect(badgeSemantics.flagsCollection.isLiveRegion, isTrue);

        // 2) inProgressOrRetryable
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: sessionId,
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                _buildInProgressReceipt(planA),
              ],
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('状态：进行中/可重试'), findsOneWidget);

        // 3) blockedRequiresIntervention
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: sessionId,
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                _buildCompletedReceipt(planA),
                _buildBlockedReceipt(planB),
              ],
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('状态：已阻断需介入'), findsOneWidget);

        // 4) Error card (tampered JSON) -> Fail-Closed hides copySummaryKey
        final validBundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            _buildCompletedReceipt(planA),
          ],
        );
        final tampered = Map<String, Object?>.from(validBundle.toJson())
          ..['bundleSha256'] = '0' * 64;

        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip.fromBundleJson(
              rawBundleJson: jsonEncode(tampered),
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('xd10_audit_bundle_error_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：校验阻断'), findsOneWidget);
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copySummaryKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected) on chips/toggle/rows and renders filterEmptyKey',
      (WidgetTester tester) async {
        const sessionId = 'sess-x27-t2';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-only-ok');

        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: sessionId,
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                _buildCompletedReceipt(planA),
              ],
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        final allChipSem = tester.getSemantics(
          find.byKey(const Key('xd10_audit_filter_all')),
        );
        expect(allChipSem.flagsCollection.isButton, isTrue);
        expect(allChipSem.flagsCollection.isSelected, Tristate.isTrue);

        final blockedChipFinder = find.byKey(
          const Key('xd10_audit_filter_blocked'),
        );
        expect(
          tester.getSemantics(blockedChipFinder).flagsCollection.isSelected,
          Tristate.isFalse,
        );

        await tester.tap(blockedChipFinder);
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(blockedChipFinder).flagsCollection.isSelected,
          Tristate.isTrue,
        );
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.filterEmptyKey),
          findsOneWidget,
        );

        final hashToggleFinder = find.byKey(
          const Key('xd10_audit_hash_chain_toggle'),
        );
        expect(
          tester.getSemantics(hashToggleFinder).flagsCollection.isButton,
          isTrue,
        );
        expect(
          tester.getSemantics(hashToggleFinder).flagsCollection.isSelected,
          Tristate.isFalse,
        );
        await tester.tap(hashToggleFinder);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(hashToggleFinder).flagsCollection.isSelected,
          Tristate.isTrue,
        );
        expect(
          find.byKey(const Key('xd10_audit_hash_chain_panel')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, one-tap clipboard copy & multi-route timer-free auto-reset',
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

        const sessionId = 'sess-x27-t3';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-sum-1');
        final receiptA = _buildCompletedReceipt(planA);
        final bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receiptA],
        );
        final verification = ComputeSessionAuditBundleBuilder.verify(bundle);

        final s1 = CrossDeviceSessionAuditBundleStrip.buildDeterministicAuditSummary(
          bundle: bundle,
          verification: verification,
        );
        final s2 = CrossDeviceSessionAuditBundleStrip.buildDeterministicAuditSummary(
          bundle: bundle,
          verification: verification,
        );
        expect(s1, equals(s2));
        expect(s1, contains(sessionId));
        expect(s1, contains(bundle.bundleSha256));
        for (final lock in CrossDeviceSessionAuditBundleStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: sessionId,
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                receiptA,
              ],
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        // Tap copy -> clipboard set & copiedBadgeKey visible with liveRegion
        await tester.tap(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(clipboardText, equals(s1));
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(
                find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
              )
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Route 1: switching filter resets copiedBadgeKey
        await tester.tap(find.byKey(const Key('xd10_audit_filter_ready')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsNothing,
        );

        // Route 2: toggling hash chain resets copiedBadgeKey
        await tester.tap(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('xd10_audit_hash_chain_toggle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsNothing,
        );

        // Route 3: tapping workload row resets copiedBadgeKey
        await tester.tap(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copySummaryKey),
        );
        await tester.pumpAndSettle();
        final rowFinder = find.byKey(const Key('xd10_audit_workload_wl-sum-1'));
        await tester.ensureVisible(rowFinder);
        await tester.pumpAndSettle();
        await tester.tap(rowFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsNothing,
        );

        // Route 4: didUpdateWidget resets copiedBadgeKey
        final copyFinder = find.byKey(
          CrossDeviceSessionAuditBundleStrip.copySummaryKey,
        );
        await tester.ensureVisible(copyFinder);
        await tester.pumpAndSettle();
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsOneWidget,
        );
        final planB = _buildPlan(sessionId: 'sess-x27-t3-b', workloadId: 'wl-2');
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceSessionAuditBundleStrip(
              sessionId: 'sess-x27-t3-b',
              finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                _buildCompletedReceipt(planB),
              ],
            ),
            size: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceSessionAuditBundleStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        const sessionId = 'sess-x27-t4';
        final planA = _buildPlan(sessionId: sessionId, workloadId: 'wl-vp-1');
        final receiptA = _buildCompletedReceipt(planA);

        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details);

          await tester.pumpWidget(
            _wrapViewport(
              CrossDeviceSessionAuditBundleStrip(
                sessionId: sessionId,
                finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
                  receiptA,
                ],
              ),
              size: size,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const Key('xd10_audit_hash_chain_toggle')),
          );
          await tester.pumpAndSettle();

          FlutterError.onError = prevOnError;
          expect(errors, isEmpty, reason: 'Overflow or error at $size');

          for (final key in <Key>[
            CrossDeviceSessionAuditBundleStrip.copySummaryKey,
            const Key('xd10_audit_hash_chain_toggle'),
            const Key('xd10_audit_filter_all'),
            const Key('xd10_audit_filter_ready'),
            const Key('xd10_audit_filter_in_progress'),
            const Key('xd10_audit_filter_blocked'),
            const Key('xd10_audit_workload_wl-vp-1'),
          ]) {
            final s = tester.getSize(find.byKey(key));
            expect(
              s.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width at $size',
            );
            expect(
              s.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height at $size',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe, redline & 5 permanentHonestyLocks guard',
      () {
        expect(
          CrossDeviceSessionAuditBundleStrip.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'verifiedOnLinuxOnly=true',
            'sixPlatformVerified=false',
            'physicalDeviceVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final src = File(
          'lib/cross_device_session_audit_bundle_strip.dart',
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
          expect(
            forbidden.hasMatch(src),
            isFalse,
            reason: 'Forbidden pattern matched: ${forbidden.pattern}',
          );
        }
      },
    );
  });
}
