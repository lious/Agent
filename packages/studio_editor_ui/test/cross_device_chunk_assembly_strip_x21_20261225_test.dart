import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_chunk_assembly_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputeWorkloadPartitionPlan _makePlan({
  String sessionId = 'sess-x21',
  String workloadId = 'wl-x21',
}) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    request: ComputeWorkloadPartitionRequest(
      workloadId: workloadId,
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

ComputeWorkloadChunkAssembler _makeReadyAssembler() {
  final plan = _makePlan(sessionId: 'sess-x21-ready', workloadId: 'wl-x21-ready');
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  for (final chunk in plan.chunks) {
    assembler.recordChunkSuccess(
      jobId: chunk.jobId,
      startUs: chunk.startUs,
      endUs: chunk.endUs,
      artifactDigest: 'sha256-ready-${chunk.chunkIndex}',
      producedByPeerId: 'peer-linux-a',
    );
  }
  return assembler;
}

ComputeWorkloadChunkAssembler _makeMixedWithFailureAssembler() {
  final plan = _makePlan(sessionId: 'sess-x21-fail', workloadId: 'wl-x21-fail');
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final c0 = plan.chunks[0];
  final c1 = plan.chunks[1];
  assembler.recordChunkSuccess(
    jobId: c0.jobId,
    startUs: c0.startUs,
    endUs: c0.endUs,
    artifactDigest: 'sha256-c0',
    producedByPeerId: 'peer-linux-a',
  );
  assembler.recordChunkFailure(
    jobId: c1.jobId,
    failureReason: 'WORKER_TIMEOUT',
    failedPeerId: 'peer-linux-a',
  );
  return assembler;
}

ComputeWorkloadChunkAssembler _makeInProgressAssembler() {
  final plan = _makePlan(sessionId: 'sess-x21-prog', workloadId: 'wl-x21-prog');
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final c0 = plan.chunks[0];
  assembler.recordChunkSuccess(
    jobId: c0.jobId,
    startUs: c0.startUs,
    endUs: c0.endUs,
    artifactDigest: 'sha256-prog-c0',
    producedByPeerId: 'peer-linux-a',
  );
  return assembler;
}

Widget _wrapStrip(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('CrossDeviceChunkAssemblyStrip (Slice X21 TDD)', () {
    testWidgets(
      'T1: preserves 7 legacy Keys, 4-state status badge, Semantics(selected) & Fail-Closed guard',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // 1. Ready state.
        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip(
              assembler: _makeReadyAssembler(),
              onCollectRetryRequirements: (_) {},
            ),
          ),
        );
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.honestyBannerKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.statusBadgeKey), findsOneWidget);
        expect(find.text('可汇合就绪'), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterAllKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterCompletedKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterFailedKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterPendingKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.collectRetryButtonKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copySummaryKey), findsOneWidget);

        // Verify Semantics(selected: true) on active filter.
        final allSemantics = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(CrossDeviceChunkAssemblyStrip.filterAllKey),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(allSemantics.properties.button, isTrue);
        expect(allSemantics.properties.selected, isTrue);

        // 2. Failed chunks state.
        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip(
              assembler: _makeMixedWithFailureAssembler(),
              onCollectRetryRequirements: (_) {},
            ),
          ),
        );
        expect(find.text('存在失败分片'), findsOneWidget);

        // 3. In-progress state (no failures, pending remaining).
        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip(
              assembler: _makeInProgressAssembler(),
              onCollectRetryRequirements: (_) {},
            ),
          ),
        );
        expect(find.text('汇合进行中'), findsOneWidget);

        // 4. Fail-Closed state hides copy button and copied badge.
        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip.fromBuilder(
              assemblerBuilder: () => throw StateError('conflicting replay'),
            ),
          ),
        );
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.failClosedBlockKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.honestyBannerKey), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.statusBadgeKey), findsOneWidget);
        expect(find.text('校验阻断'), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copySummaryKey), findsNothing);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T2: 4-state filters with live counts and inline filterEmptyKey card',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip(
              assembler: _makeInProgressAssembler(),
              onCollectRetryRequirements: (_) {},
            ),
          ),
        );

        expect(find.text('全部 (3)'), findsOneWidget);
        expect(find.text('已完成 (1)'), findsOneWidget);
        expect(find.text('失败 (0)'), findsOneWidget);
        expect(find.text('待执行 (2)'), findsOneWidget);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterEmptyKey), findsNothing);

        // Switch to failed (0) -> inline empty card.
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.filterFailedKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterEmptyKey), findsOneWidget);

        // Switch back to all -> restores chunk list.
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.filterAllKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.filterEmptyKey), findsNothing);
        expect(find.textContaining('sha256-prog-c0'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final assembler1 = _makeMixedWithFailureAssembler();
        final report1 = assembler1.buildReport();
        final summaryA =
            CrossDeviceChunkAssemblyStrip.buildDeterministicAssemblySummary(report1);
        final summaryB =
            CrossDeviceChunkAssemblyStrip.buildDeterministicAssemblySummary(report1);
        expect(summaryA, equals(summaryB));
        expect(summaryA, contains('schema=${ComputeWorkloadAssemblyReport.schemaId}'));
        expect(summaryA, contains('sessionId=sess-x21-fail'));
        expect(summaryA, contains('workloadId=wl-x21-fail'));
        expect(summaryA, contains('assemblyReady=false'));
        expect(summaryA, contains('WORKER_TIMEOUT'));
        for (final lock in CrossDeviceChunkAssemblyStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }

        int collectCalls = 0;
        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip(
              assembler: assembler1,
              onCollectRetryRequirements: (_) => collectCalls++,
            ),
          ),
        );

        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsNothing);
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.copySummaryKey));
        await tester.pump();
        expect(copiedText, equals(summaryA));
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsOneWidget);

        // Route 1: switching filter resets copied badge.
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.filterCompletedKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsNothing);

        // Copy again, then Route 2: tapping collectRetryButtonKey resets copied badge.
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.copySummaryKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsOneWidget);

        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.collectRetryButtonKey));
        await tester.pump();
        expect(collectCalls, 1);
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsNothing);

        // Copy again, then Route 3: didUpdateWidget with new assembler resets copied badge.
        await tester.tap(find.byKey(CrossDeviceChunkAssemblyStrip.copySummaryKey));
        await tester.pump();
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsOneWidget);

        await tester.pumpWidget(
          _wrapStrip(
            CrossDeviceChunkAssemblyStrip(
              assembler: _makeReadyAssembler(),
              onCollectRetryRequirements: (_) => collectCalls++,
            ),
          ),
        );
        expect(find.byKey(CrossDeviceChunkAssemblyStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow on 1280x800, 390x844, 844x390 & >=48x48dp on all 6 controls',
      (WidgetTester tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        final assembler = _makeMixedWithFailureAssembler();
        for (final viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final errors = <FlutterErrorDetails>[];
          final prevHandler = FlutterError.onError;
          FlutterError.onError = errors.add;

          await tester.pumpWidget(
            _wrapStrip(
              CrossDeviceChunkAssemblyStrip(
                assembler: assembler,
                onCollectRetryRequirements: (_) {},
              ),
            ),
          );
          await tester.pump();
          FlutterError.onError = prevHandler;

          expect(
            errors,
            isEmpty,
            reason: 'Unexpected FlutterError on viewport $viewport: $errors',
          );

          final controlKeys = <Key>[
            CrossDeviceChunkAssemblyStrip.filterAllKey,
            CrossDeviceChunkAssemblyStrip.filterCompletedKey,
            CrossDeviceChunkAssemblyStrip.filterFailedKey,
            CrossDeviceChunkAssemblyStrip.filterPendingKey,
            CrossDeviceChunkAssemblyStrip.collectRetryButtonKey,
            CrossDeviceChunkAssemblyStrip.copySummaryKey,
          ];
          for (final key in controlKeys) {
            final size = tester.getSize(find.byKey(key));
            expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width on $viewport');
            expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height on $viewport');
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/cross_device_chunk_assembly_strip.dart', () {
      final file = File('lib/cross_device_chunk_assembly_strip.dart');
      expect(file.existsSync(), isTrue);
      final raw = file.readAsStringSync();
      final codeLines = raw
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in <String>[
        'dart:io',
        'dart:ffi',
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
        expect(codeLines.contains(forbidden), isFalse, reason: 'Forbidden token: $forbidden');
      }

      expect(
        CrossDeviceChunkAssemblyStrip.permanentHonestyLocks,
        equals(<String>[
          'directRtcAvailable=false',
          'sixPlatformVerified=false',
          'previewExportConsistent=false',
          'i023Closed=false',
          'physicalDeviceVerified=false',
        ]),
      );
    });
  });
}
