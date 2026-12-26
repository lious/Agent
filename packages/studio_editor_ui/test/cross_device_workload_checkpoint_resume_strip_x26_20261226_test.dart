import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_workload_checkpoint_resume_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  ComputePeerCapabilityProfile makePeer(
    String id, {
    bool online = true,
    bool acceptsRemoteJobs = true,
    bool hasLgplHardwareLane = true,
    bool hasLgplCpuLane = true,
    bool gplBlocked = false,
    int activeJobs = 0,
    int maxConcurrentJobs = 2,
  }) {
    return ComputePeerCapabilityProfile(
      peerId: id,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      hasLgplHardwareLane: hasLgplHardwareLane,
      hasLgplCpuLane: hasLgplCpuLane,
      gplBlocked: gplBlocked,
      activeJobs: activeJobs,
      maxConcurrentJobs: maxConcurrentJobs,
      realDeviceVerified: false,
    );
  }

  ComputeWorkloadPartitionPlan buildThreeChunkPlan({
    String sessionId = 'sess-x26-cp',
    String workloadId = 'wl-x26-render',
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      peers: <ComputePeerCapabilityProfile>[
        makePeer('peer-a', maxConcurrentJobs: 2),
        makePeer('peer-b', maxConcurrentJobs: 2),
      ],
      request: ComputeWorkloadPartitionRequest(
        workloadId: workloadId,
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 3000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 500000,
        maxChunks: 4,
      ),
    );
  }

  ComputeWorkloadAssemblyReport buildMixedReport(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    final c0 = plan.chunks[0];
    final c2 = plan.chunks[2];
    assembler.recordChunkSuccess(
      jobId: c0.jobId,
      startUs: c0.startUs,
      endUs: c0.endUs,
      artifactDigest: 'a' * 64,
      producedByPeerId: c0.decision.selectedPeerId,
      executedViaLocalFallback:
          c0.decision.executionMode == ComputeExecutionMode.localFallback,
    );
    assembler.recordChunkFailure(
      jobId: c2.jobId,
      failureReason: 'peer_timeout',
      failedPeerId: c2.decision.selectedPeerId,
    );
    return assembler.buildReport();
  }

  ComputeWorkloadAssemblyReport buildAllCompletedReport(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    for (var i = 0; i < plan.chunks.length; i++) {
      final c = plan.chunks[i];
      assembler.recordChunkSuccess(
        jobId: c.jobId,
        startUs: c.startUs,
        endUs: c.endUs,
        artifactDigest: '${i + 1}' * 64,
        producedByPeerId: c.decision.selectedPeerId,
        executedViaLocalFallback:
            c.decision.executionMode == ComputeExecutionMode.localFallback,
      );
    }
    return assembler.buildReport();
  }

  Widget wrapHost(Widget child, {double width = 1080, double height = 800}) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: width,
          height: height,
          child: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  group('Slice X26: CrossDeviceWorkloadCheckpointResumeStrip CapCut polish', () {
    testWidgets(
      'T1: preserves legacy constructors & keys, renders 5-state liveRegion statusBadgeKey, filterEmptyKey, and Fail-Closed hides copy on error',
      (WidgetTester tester) async {
        final plan = buildThreeChunkPlan();
        final mixedReport = buildMixedReport(plan);
        final allCompletedReport = buildAllCompletedReport(plan);
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 2),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];

        // 1) Remote resume ready (coordinator + online peers + 2 incomplete chunks)
        await tester.pumpWidget(
          wrapHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: plan,
              assemblyReport: mixedReport,
              availablePeers: peers,
              initialLocalRole: ComputeSessionRole.coordinator,
            ),
          ),
        );
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：远端续跑就绪'), findsOneWidget);
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey),
          findsOneWidget,
        );
        expect(find.byKey(const Key('xd10_checkpoint_preserved_0')), findsOneWidget);
        expect(find.byKey(const Key('xd10_checkpoint_resumed_1')), findsOneWidget);
        expect(find.byKey(const Key('xd10_checkpoint_resumed_2')), findsOneWidget);

        // Verify liveRegion Semantics on statusBadgeKey
        final badgeSemantics = tester.getSemantics(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.statusBadgeKey),
        );
        expect(badgeSemantics.flagsCollection.isLiveRegion, isTrue);

        // 2) Local fallback state (switch to standalone)
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_role_standalone')),
        );
        await tester.pump();
        expect(find.text('状态：存在本地回落'), findsOneWidget);

        // 3) All preserved completed state + filterEmptyKey when filtering resumed
        await tester.pumpWidget(
          wrapHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: plan,
              assemblyReport: allCompletedReport,
              availablePeers: peers,
              initialLocalRole: ComputeSessionRole.coordinator,
            ),
          ),
        );
        expect(find.text('状态：全量保留完成'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_filter_resumed')),
        );
        await tester.pump();
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(find.text('当前筛选条件下无可展示分片。'), findsOneWidget);

        // 4) Error card state via fromCheckpointJson: status=校验阻断 + Fail-Closed hide copy
        await tester.pumpWidget(
          wrapHost(
            CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson(
              checkpointJson: const <String, Object?>{
                'schema': 'invalid.schema.v0',
              },
              availablePeers: peers,
            ),
          ),
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_resume_error_card')),
          findsOneWidget,
        );
        expect(find.text('状态：校验阻断'), findsOneWidget);
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey),
          findsNothing,
        );
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T2: role, filter, and copy controls expose MergeSemantics + Semantics(button: true, selected)',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          final plan = buildThreeChunkPlan();
          final report = buildMixedReport(plan);
          final peers = <ComputePeerCapabilityProfile>[
            makePeer('peer-a', maxConcurrentJobs: 2),
          ];

          await tester.pumpWidget(
            wrapHost(
              CrossDeviceWorkloadCheckpointResumeStrip(
                partitionPlan: plan,
                assemblyReport: report,
                availablePeers: peers,
                initialLocalRole: ComputeSessionRole.coordinator,
              ),
            ),
          );

          final coordNode = tester.getSemantics(
            find.byKey(const Key('xd10_checkpoint_role_coordinator')),
          );
          final standaloneNode = tester.getSemantics(
            find.byKey(const Key('xd10_checkpoint_role_standalone')),
          );
          final filterAllNode = tester.getSemantics(
            find.byKey(const Key('xd10_checkpoint_filter_all')),
          );
          final filterPreservedNode = tester.getSemantics(
            find.byKey(const Key('xd10_checkpoint_filter_preserved')),
          );
          final copyNode = tester.getSemantics(
            find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey),
          );

          expect(coordNode.flagsCollection.isButton, isTrue);
          expect(coordNode.flagsCollection.isSelected, Tristate.isTrue);
          expect(standaloneNode.flagsCollection.isButton, isTrue);
          expect(standaloneNode.flagsCollection.isSelected, Tristate.isFalse);
          expect(filterAllNode.flagsCollection.isButton, isTrue);
          expect(filterAllNode.flagsCollection.isSelected, Tristate.isTrue);
          expect(filterPreservedNode.flagsCollection.isButton, isTrue);
          expect(filterPreservedNode.flagsCollection.isSelected, Tristate.isFalse);
          expect(copyNode.flagsCollection.isButton, isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: deterministic zero-clock buildDeterministicCheckpointSummary + clipboard copy + timer-free multi-route auto-reset',
      (WidgetTester tester) async {
        String? copiedClipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<Object?, Object?>;
              copiedClipboardText = args['text'] as String?;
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

        final plan = buildThreeChunkPlan();
        final report = buildMixedReport(plan);
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 2),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];
        final checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: plan,
          assemblyReport: report,
        );
        final resumePlan = ComputeSessionWorkloadCheckpointPlanner.planResume(
          checkpoint: checkpoint,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: peers,
        );

        final s1 =
            CrossDeviceWorkloadCheckpointResumeStrip.buildDeterministicCheckpointSummary(
              checkpoint: checkpoint,
              resumePlan: resumePlan,
              localRole: ComputeSessionRole.coordinator,
            );
        final s2 =
            CrossDeviceWorkloadCheckpointResumeStrip.buildDeterministicCheckpointSummary(
              checkpoint: checkpoint,
              resumePlan: resumePlan,
              localRole: ComputeSessionRole.coordinator,
            );
        expect(s1, equals(s2));
        expect(s1, contains(checkpoint.sessionId));
        expect(s1, contains(checkpoint.workloadId));
        expect(s1, contains(checkpoint.checkpointSha256));
        expect(s1, contains(resumePlan.sourceCheckpointSha256));
        expect(s1, contains(resumePlan.resumePlanSha256));
        for (final lock
            in CrossDeviceWorkloadCheckpointResumeStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        await tester.pumpWidget(
          wrapHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: plan,
              assemblyReport: report,
              availablePeers: peers,
              initialLocalRole: ComputeSessionRole.coordinator,
            ),
          ),
        );

        await tester.tap(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey),
        );
        await tester.pump();
        expect(copiedClipboardText, equals(s1));
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsOneWidget,
        );

        // Route 1: switching role resets copied badge without Timer
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_role_standalone')),
        );
        await tester.pump();
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsNothing,
        );

        // Route 2: copy again, switching filter resets copied badge
        await tester.tap(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey),
        );
        await tester.pump();
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('xd10_checkpoint_filter_preserved')),
        );
        await tester.pump();
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsNothing,
        );

        // Route 3: copy again, didUpdateWidget with new input resets copied badge
        await tester.tap(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey),
        );
        await tester.pump();
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.pumpWidget(
          wrapHost(
            CrossDeviceWorkloadCheckpointResumeStrip(
              partitionPlan: buildThreeChunkPlan(workloadId: 'wl-x26-render-2'),
              assemblyReport: buildMixedReport(
                buildThreeChunkPlan(workloadId: 'wl-x26-render-2'),
              ),
              availablePeers: peers,
              initialLocalRole: ComputeSessionRole.coordinator,
            ),
          ),
        );
        expect(
          find.byKey(CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, and 844x390',
      (WidgetTester tester) async {
        final plan = buildThreeChunkPlan();
        final report = buildMixedReport(plan);
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 2),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];

        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            wrapHost(
              CrossDeviceWorkloadCheckpointResumeStrip(
                partitionPlan: plan,
                assemblyReport: report,
                availablePeers: peers,
              ),
              width: vp.width,
              height: vp.height,
            ),
          );
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            const Key('xd10_checkpoint_role_coordinator'),
            const Key('xd10_checkpoint_role_standalone'),
            const Key('xd10_checkpoint_filter_all'),
            const Key('xd10_checkpoint_filter_preserved'),
            const Key('xd10_checkpoint_filter_resumed'),
            CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey,
          ]) {
            final size = tester.getSize(find.byKey(key));
            expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }

          // Also verify error card does not overflow on narrow screens
          await tester.pumpWidget(
            wrapHost(
              CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson(
                checkpointJson: const <String, Object?>{'schema': 'bad'},
                availablePeers: peers,
              ),
              width: vp.width,
              height: vp.height,
            ),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    test(
      'T5: static Web-safe, redline, and 5 permanentHonestyLocks guard',
      () {
        expect(
          CrossDeviceWorkloadCheckpointResumeStrip.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'previewExportConsistent=false',
            'sixPlatformVerified=false',
            'physicalDeviceVerified=false',
            'verifiedOnLinuxOnly=true',
          ]),
        );

        final src = File(
          'lib/cross_device_workload_checkpoint_resume_strip.dart',
        ).readAsStringSync();
        final codeOnly = src
            .split('\n')
            .map((line) => line.split('//').first)
            .join('\n');

        expect(codeOnly, isNot(contains('dart:io')));
        expect(codeOnly, isNot(contains('dart:ffi')));
        expect(codeOnly, isNot(contains('dart:isolate')));
        expect(codeOnly, isNot(contains('dart:html')));
        expect(codeOnly, isNot(contains('package:flutter/material.dart')));
        expect(codeOnly, isNot(contains('package:studio_sdk/')));
        expect(codeOnly, isNot(contains(RegExp(r'Color\s*\(\s*0x'))));
        expect(
          codeOnly,
          isNot(
            contains(
              RegExp(
                r'\b(showDialog|AlertDialog|SimpleDialog|Dialog|showModalBottomSheet)\b',
              ),
            ),
          ),
        );
        expect(codeOnly, isNot(contains('DateTime.now')));
        expect(codeOnly, isNot(contains('Timer.')));
      },
    );
  });
}
