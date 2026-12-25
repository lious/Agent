import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_multi_workload_scheduler_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _peer(
  String peerId, {
  int maxConcurrentJobs = 2,
}) {
  return ComputePeerCapabilityProfile(
    peerId: peerId,
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: maxConcurrentJobs,
  );
}

List<ComputePeerCapabilityProfile> _peers({int gpu1Slots = 2, int gpu2Slots = 1}) {
  return <ComputePeerCapabilityProfile>[
    _peer('peer-gpu-1', maxConcurrentJobs: gpu1Slots),
    _peer('peer-gpu-2', maxConcurrentJobs: gpu2Slots),
  ];
}

List<ComputePrioritizedWorkloadSpec> _workloads() {
  return const <ComputePrioritizedWorkloadSpec>[
    ComputePrioritizedWorkloadSpec(
      priority: ComputeWorkloadPriority.background,
      submissionOrder: 0,
      request: ComputeWorkloadPartitionRequest(
        workloadId: 'wl-bg-01',
        kind: ComputeWorkloadKind.audioWaveform,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 1000000,
      ),
    ),
    ComputePrioritizedWorkloadSpec(
      priority: ComputeWorkloadPriority.critical,
      submissionOrder: 2,
      request: ComputeWorkloadPartitionRequest(
        workloadId: 'wl-crit-01',
        kind: ComputeWorkloadKind.proxyTranscode,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 1000000,
      ),
    ),
    ComputePrioritizedWorkloadSpec(
      priority: ComputeWorkloadPriority.high,
      submissionOrder: 1,
      request: ComputeWorkloadPartitionRequest(
        workloadId: 'wl-high-01',
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 1000000,
      ),
    ),
  ];
}

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(width: size.width, child: child),
        ),
      ),
    ),
  );
}

void main() {
  group('Slice X18: CrossDeviceMultiWorkloadSchedulerStrip polish TDD', () {
    testWidgets(
      'T1: status badge semantic states & legacy Keys preserved across remote/mixed/standalone/fail-closed',
      (tester) async {
        // Mixed schedule (3 remote slots vs 6 total chunks -> remote + local).
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-x18-mixed',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(gpu1Slots: 2, gpu2Slots: 1),
              workloads: _workloads(),
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_multi_status_badge')), findsOneWidget);
        expect(find.text('混合调度'), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_count_workloads')), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_count_chunks')), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_count_remote')), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_count_local')), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_schedule_sha256')), findsOneWidget);
        expect(find.textContaining('directRtcAvailable=false'), findsOneWidget);

        // Full remote schedule (6 slots >= 6 chunks -> 全远端并行).
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-x18-remote',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(gpu1Slots: 4, gpu2Slots: 4),
              workloads: _workloads(),
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_multi_status_badge')), findsOneWidget);
        expect(find.text('全远端并行'), findsOneWidget);

        // Standalone -> 单机本地.
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-x18-standalone',
              initialLocalRole: ComputeSessionRole.standalone,
              peers: _peers(),
              workloads: _workloads(),
            ),
          ),
        );
        expect(find.text('单机本地'), findsOneWidget);

        // Fail-Closed error state (empty sessionId) -> 校验阻断.
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: '',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(),
              workloads: _workloads(),
            ),
          ),
        );
        expect(
          find.byKey(const Key('xd10_multi_workload_error_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('xd10_multi_status_badge')), findsOneWidget);
        expect(find.text('校验阻断'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: priority filter chips show live counts, highlight active state, and render empty-state Key',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-x18-filter',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(),
              workloads: _workloads(),
            ),
          ),
        );

        expect(find.text('全部 (3)'), findsOneWidget);
        expect(find.text('critical (1)'), findsOneWidget);
        expect(find.text('high (1)'), findsOneWidget);
        expect(find.text('normal (0)'), findsOneWidget);
        expect(find.text('background (1)'), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_filter_empty')), findsNothing);

        // Tap normal (0) -> inline empty state Key appears.
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_filter_normal')));
        await tester.tap(find.byKey(const Key('xd10_multi_filter_normal')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_filter_empty')), findsOneWidget);

        // Tap critical (1) -> empty state disappears, 1 card visible.
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_filter_critical')));
        await tester.tap(find.byKey(const Key('xd10_multi_filter_critical')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_filter_empty')), findsNothing);
        expect(find.byKey(const Key('xd10_multi_workload_card_0')), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic schedule summary, clipboard copy, 3-way auto-reset receipt & Fail-Closed hiding',
      (tester) async {
        final schedule = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-x18-copy',
          localRole: ComputeSessionRole.coordinator,
          peers: _peers(),
          workloads: _workloads(),
        );
        final summaryA = CrossDeviceMultiWorkloadSchedulerStrip
            .buildDeterministicScheduleSummary(schedule);
        final summaryB = CrossDeviceMultiWorkloadSchedulerStrip
            .buildDeterministicScheduleSummary(schedule);
        expect(summaryA, equals(summaryB));
        expect(summaryA, contains(schedule.scheduleSha256));
        for (final lock
            in CrossDeviceMultiWorkloadSchedulerStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }
        expect(
          CrossDeviceMultiWorkloadSchedulerStrip.permanentHonestyLocks.length,
          equals(5),
        );

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-x18-copy',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(),
              workloads: _workloads(),
            ),
          ),
        );

        expect(find.byKey(const Key('xd10_multi_copy_summary')), findsOneWidget);
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsNothing);

        await tester.ensureVisible(find.byKey(const Key('xd10_multi_copy_summary')));
        await tester.tap(find.byKey(const Key('xd10_multi_copy_summary')));
        await tester.pumpAndSettle();
        expect(copiedText, equals(summaryA));
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsOneWidget);

        // Auto-reset 1: switch filter.
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_filter_critical')));
        await tester.tap(find.byKey(const Key('xd10_multi_filter_critical')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsNothing);

        // Copy again, then auto-reset 2: switch role.
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_copy_summary')));
        await tester.tap(find.byKey(const Key('xd10_multi_copy_summary')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_role_standalone')));
        await tester.tap(find.byKey(const Key('xd10_multi_role_standalone')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsNothing);

        // Copy again, then auto-reset 3: didUpdateWidget.
        await tester.ensureVisible(find.byKey(const Key('xd10_multi_copy_summary')));
        await tester.tap(find.byKey(const Key('xd10_multi_copy_summary')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsOneWidget);
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: 'sess-x18-copy-v2',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(),
              workloads: _workloads(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsNothing);

        // Fail-Closed hides copy button and receipt.
        await tester.pumpWidget(
          _wrap(
            CrossDeviceMultiWorkloadSchedulerStrip(
              sessionId: '',
              initialLocalRole: ComputeSessionRole.coordinator,
              peers: _peers(),
              workloads: _workloads(),
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_multi_copy_summary')), findsNothing);
        expect(find.byKey(const Key('xd10_multi_copied_badge')), findsNothing);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prevOnError);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrap(
              CrossDeviceMultiWorkloadSchedulerStrip(
                sessionId: 'sess-x18-responsive',
                initialLocalRole: ComputeSessionRole.coordinator,
                peers: _peers(),
                workloads: _workloads(),
              ),
              size: size,
            ),
          );
          await tester.pumpAndSettle();

          for (final key in const <Key>[
            Key('xd10_multi_copy_summary'),
            Key('xd10_multi_role_coordinator'),
            Key('xd10_multi_role_standalone'),
            Key('xd10_multi_filter_all'),
            Key('xd10_multi_filter_critical'),
            Key('xd10_multi_filter_high'),
            Key('xd10_multi_filter_normal'),
            Key('xd10_multi_filter_background'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
          }
        }
        expect(errors, isEmpty);
      },
    );

    test('T5: static Web-safe & UI redline guard', () {
      final src = File(
        'lib/cross_device_multi_workload_scheduler_strip.dart',
      ).readAsStringSync();
      final codeOnly = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'package:studio_sdk/studio_sdk.dart',
        'package:studio_editor_ui/studio_editor_ui.dart',
      ]) {
        expect(codeOnly.contains(forbidden), isFalse, reason: forbidden);
      }
      expect(
        CrossDeviceMultiWorkloadSchedulerStrip.permanentHonestyLocks,
        containsAll(const <String>[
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
