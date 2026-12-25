import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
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

List<ComputePeerCapabilityProfile> _samplePeers() =>
    <ComputePeerCapabilityProfile>[_makePeer('peer-a'), _makePeer('peer-b')];

ComputeWorkloadPartitionPlan _buildPlan({
  String sessionId = 'sess-x7',
  String workloadId = 'wl-x7',
}) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    peers: _samplePeers(),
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

ComputeSessionTelemetryInputs _buildTelemetry({
  String sessionId = 'sess-x7',
  String workloadId = 'wl-x7',
  int snapshotAtMs = 1000,
}) {
  final plan = _buildPlan(sessionId: sessionId, workloadId: workloadId);
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  return ComputeSessionTelemetryInputs(
    activePartitionPlan: plan,
    activeAssemblyReport: assembler.buildReport(),
    snapshotAtMs: snapshotAtMs,
  );
}

Widget _wrapHost(Widget child, {Size size = const Size(1280, 800)}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('Slice X7: DevicePairingPanel live dispatch subscription wiring', () {
    testWidgets(
      'T1: backward compatible static & legacy listenable modes stay intact and hide reset without bundleListenable',
      (WidgetTester tester) async {
        var resetTapped = 0;
        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              key: const ValueKey('static-panel'),
              onResetCrossDeviceLiveTelemetry: () => resetTapped++,
            ),
          ),
        );

        expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );

        await _tapVisible(
          tester,
          find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsNothing,
        );
        expect(resetTapped, 0);

        final legacyNotifier = ValueNotifier<CrossDeviceDiagnosticsData?>(null);
        addTearDown(legacyNotifier.dispose);

        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              key: const ValueKey('legacy-panel'),
              crossDeviceDiagnosticsListenable: legacyNotifier,
            ),
          ),
        );
        await _tapVisible(
          tester,
          find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );

        final legacyPlan = _buildPlan(workloadId: 'wl-legacy-x7');
        legacyNotifier.value = CrossDeviceDiagnosticsData(
          initialRole: ComputeSessionRole.coordinator,
          peers: _samplePeers(),
          partitionPlan: legacyPlan,
          assemblyReport: ComputeWorkloadChunkAssembler.fromPlan(
            legacyPlan,
          ).buildReport(),
        );
        await tester.pump();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T2: live controller updates DevicePairingPanel dock in place and resets to honest empty state',
      (WidgetTester tester) async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-x7-live',
          initialRole: ComputeSessionRole.coordinator,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              crossDeviceLiveBundleListenable: controller.bundleListenable,
              onResetCrossDeviceLiveTelemetry: controller.resetToStandalone,
            ),
          ),
        );

        await _tapVisible(
          tester,
          find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );

        final ok = controller.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _buildTelemetry(
            sessionId: 'sess-x7-live',
            workloadId: 'wl-x7-live-1',
            snapshotAtMs: 2000,
          ),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(ok, isTrue);
        await tester.pump();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(find.textContaining('角色 coordinator · 在线远端节点 2'), findsOneWidget);
        expect(controller.bundleListenable.value?.directRtcAvailable, isFalse);
        expect(controller.bundleListenable.value?.sixPlatformVerified, isFalse);
        expect(
          controller.bundleListenable.value?.previewExportConsistent,
          isFalse,
        );
        for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
          expect(find.text(lock), findsOneWidget);
        }

        final resetFinder = find.byKey(
          CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey,
        );
        expect(resetFinder, findsOneWidget);
        final resetSize = tester.getSize(resetFinder);
        expect(resetSize.width, greaterThanOrEqualTo(48));
        expect(resetSize.height, greaterThanOrEqualTo(48));

        await _tapVisible(tester, resetFinder);
        expect(controller.bundleListenable.value, isNull);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: bundleListenable strictly overrides static data and stream errors fail closed without losing valid live state',
      (WidgetTester tester) async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-x7-stream',
          initialRole: ComputeSessionRole.coordinator,
        );
        final streamController =
            StreamController<ComputeSessionTelemetryInputs?>.broadcast();
        addTearDown(() async {
          await streamController.close();
          controller.dispose();
        });
        controller.attachTelemetryStream(
          streamController.stream,
          peers: _samplePeers(),
          localRole: ComputeSessionRole.coordinator,
        );

        final stalePlan = _buildPlan(workloadId: 'wl-static-stale');
        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              crossDeviceDiagnostics: CrossDeviceDiagnosticsData(
                initialRole: ComputeSessionRole.coordinator,
                peers: _samplePeers(),
                partitionPlan: stalePlan,
                assemblyReport: ComputeWorkloadChunkAssembler.fromPlan(
                  stalePlan,
                ).buildReport(),
              ),
              crossDeviceLiveBundleListenable: controller.bundleListenable,
              onResetCrossDeviceLiveTelemetry: controller.resetToStandalone,
            ),
          ),
        );

        await _tapVisible(
          tester,
          find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );

        streamController.add(
          _buildTelemetry(
            sessionId: 'sess-x7-stream',
            workloadId: 'wl-x7-stream-ok',
            snapshotAtMs: 3000,
          ),
        );
        await tester.pump();
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(find.textContaining('角色 coordinator · 在线远端节点 2'), findsOneWidget);

        streamController.addError(StateError('injected stream error'));
        await tester.pump();
        expect(controller.lastErrorCode, 'STREAM_ERROR');
        expect(controller.rejectedUpdateCount, 1);
        expect(find.textContaining('角色 coordinator · 在线远端节点 2'), findsOneWidget);
      },
    );

    testWidgets(
      'T4: isWeb honesty and three viewports (1280x800, 390x844, 844x390) keep zero overflow, zero dialogs, and >=48x48dp touch targets',
      (WidgetTester tester) async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-x7-vp',
          initialRole: ComputeSessionRole.coordinator,
        );
        addTearDown(controller.dispose);
        controller.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _buildTelemetry(
            sessionId: 'sess-x7-vp',
            workloadId: 'wl-x7-vp',
            snapshotAtMs: 4000,
          ),
          localRole: ComputeSessionRole.coordinator,
        );

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapHost(
              DevicePairingPanel(
                key: ValueKey('vp-${size.width.toInt()}x${size.height.toInt()}'),
                isWeb: true,
                crossDeviceLiveBundleListenable: controller.bundleListenable,
                onResetCrossDeviceLiveTelemetry: controller.resetToStandalone,
              ),
              size: size,
            ),
          );
          await tester.pump();

          expect(find.textContaining('直接 RTC 当前不可用'), findsOneWidget);
          for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
            expect(find.text(lock), findsOneWidget);
          }

          await _tapVisible(
            tester,
            find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);

          final resetSize = tester.getSize(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          );
          expect(resetSize.width, greaterThanOrEqualTo(48));
          expect(resetSize.height, greaterThanOrEqualTo(48));
        }
      },
    );

    test('T5: static Web-safe and redline guard on device_pairing_panel.dart', () {
      final src = File('lib/device_pairing_panel.dart').readAsStringSync();
      final forbidden = <RegExp>[
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'Color\(0x'),
        RegExp(r'showDialog'),
        RegExp(r'AlertDialog'),
        RegExp(r'\bDialog\b'),
        RegExp(r'showModalBottomSheet'),
        RegExp(r'DateTime\.now'),
        RegExp(r'Timer\.'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
      ];
      for (final pattern in forbidden) {
        expect(
          pattern.hasMatch(src),
          isFalse,
          reason: 'Forbidden pattern $pattern matched device_pairing_panel.dart',
        );
      }
    });
  });
}
