// Slice X8 (2026-12-25):
// Top-level StudioDesktopShellApp -> ShellPanelControllers -> DevicePairingPanel
// live cross-device dispatch subscription & reset passthrough.
// Cloud Linux Flutter widget test scope only; not six-platform real-device verification.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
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
  String sessionId = 'sess-x8',
  String workloadId = 'wl-x8',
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
  String sessionId = 'sess-x8',
  String workloadId = 'wl-x8',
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

Future<void> _openPairingAndExpandDock(WidgetTester tester) async {
  final state = tester.state<StudioDesktopShellAppState>(
    find.byType(StudioDesktopShellApp),
  );
  state.openSettings(StudioFeatureEntry.devicePairing);
  await tester.pumpAndSettle();

  expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
  final toggle = find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey);
  expect(toggle, findsOneWidget);
  await tester.ensureVisible(toggle);
  await tester.pump();
  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice X8: StudioDesktopShellApp live cross-device dispatch wiring', () {
    testWidgets(
      'T1: backward compatibility — null live listenable keeps static crossDeviceDiagnostics and hides reset button',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var resetCalls = 0;
        final staticPlan = _buildPlan(
          sessionId: 'sess-x8-static',
          workloadId: 'wl-x8-static',
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.hub,
            initialWidth: 1280,
            crossDeviceDiagnostics: CrossDeviceDiagnosticsData(
              initialRole: ComputeSessionRole.coordinator,
              peers: _samplePeers(),
              partitionPlan: staticPlan,
              assemblyReport: ComputeWorkloadChunkAssembler.fromPlan(
                staticPlan,
              ).buildReport(),
            ),
            onResetCrossDeviceLiveTelemetry: () => resetCalls++,
          ),
        );
        await tester.pumpAndSettle();

        await _openPairingAndExpandDock(tester);

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(find.textContaining('wl-x8-static'), findsWidgets);
        // Must NOT expose reset button when live listenable is null.
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsNothing,
        );
        expect(resetCalls, 0);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: full StudioDesktopShellApp 2-hop live refresh updates dock inline and resets to honest empty state with >=48x48dp target',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-x8-live',
          initialRole: ComputeSessionRole.coordinator,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.hub,
            initialWidth: 1280,
            crossDeviceLiveBundleListenable: controller.bundleListenable,
            onResetCrossDeviceLiveTelemetry: controller.resetToStandalone,
          ),
        );
        await tester.pumpAndSettle();

        await _openPairingAndExpandDock(tester);

        // Initial state is honest empty before any live telemetry arrives.
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );

        // Push live telemetry -> dock refreshes inline through 2 hops.
        final ok = controller.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _buildTelemetry(
            sessionId: 'sess-x8-live',
            workloadId: 'wl-x8-live-1',
            snapshotAtMs: 2000,
          ),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(ok, isTrue);
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(
          find.textContaining('角色 coordinator · 在线远端节点 2'),
          findsOneWidget,
        );
        for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
          expect(find.text(lock), findsWidgets);
        }

        // Verify >=48x48dp reset button and inline reset to honest empty state.
        final resetBtn = find.byKey(
          CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey,
        );
        expect(resetBtn, findsOneWidget);
        final resetSize = tester.getSize(resetBtn);
        expect(resetSize.width, greaterThanOrEqualTo(48.0));
        expect(resetSize.height, greaterThanOrEqualTo(48.0));

        await tester.ensureVisible(resetBtn);
        await tester.pump();
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Web host pairingIsWeb: true and stream error fail closed without fabricating direct RTC or six-platform verification',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final stream =
            StreamController<ComputeSessionTelemetryInputs?>.broadcast();
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-x8-web',
          initialRole: ComputeSessionRole.coordinator,
        );
        addTearDown(() async {
          await stream.close();
          controller.dispose();
        });
        controller.attachTelemetryStream(
          stream.stream,
          peers: _samplePeers(),
          localRole: ComputeSessionRole.coordinator,
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.hub,
            initialWidth: 1280,
            pairingIsWeb: true,
            crossDeviceLiveBundleListenable: controller.bundleListenable,
            onResetCrossDeviceLiveTelemetry: controller.resetToStandalone,
          ),
        );
        await tester.pumpAndSettle();

        await _openPairingAndExpandDock(tester);

        expect(find.textContaining('跨设备 Web 参与标为受阻'), findsWidgets);

        stream.add(
          _buildTelemetry(
            sessionId: 'sess-x8-web',
            workloadId: 'wl-x8-web-ok',
            snapshotAtMs: 2500,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('角色 coordinator · 在线远端节点 2'),
          findsOneWidget,
        );

        stream.addError(StateError('simulated-x8-stream-drop'));
        await tester.pumpAndSettle();

        expect(controller.lastErrorCode, 'STREAM_ERROR');
        expect(controller.rejectedUpdateCount, 1);
        for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
          expect(find.text(lock), findsWidgets);
        }
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: responsive viewports 1280x800, 390x844, and 844x390 render zero overflow, zero dialogs, and >=48x48dp targets',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final controller = CrossDeviceDispatchLiveSessionController(
            sessionId: 'sess-x8-vp-${size.width.toInt()}',
            initialRole: ComputeSessionRole.coordinator,
          );
          controller.publishTelemetry(
            peers: _samplePeers(),
            telemetry: _buildTelemetry(
              sessionId: 'sess-x8-vp-${size.width.toInt()}',
              workloadId: 'wl-x8-vp',
              snapshotAtMs: 3000,
            ),
            localRole: ComputeSessionRole.coordinator,
          );

          await tester.pumpWidget(
            StudioDesktopShellApp(
              key: ValueKey<String>('x8-shell-${size.width}x${size.height}'),
              initialRoute: StudioDesktopRoute.hub,
              initialWidth: size.width,
              crossDeviceLiveBundleListenable: controller.bundleListenable,
              onResetCrossDeviceLiveTelemetry: controller.resetToStandalone,
            ),
          );
          await tester.pumpAndSettle();

          await _openPairingAndExpandDock(tester);

          final resetBtn = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey,
          );
          expect(resetBtn, findsOneWidget);
          final btnSize = tester.getSize(resetBtn);
          expect(btnSize.width, greaterThanOrEqualTo(48.0));
          expect(btnSize.height, greaterThanOrEqualTo(48.0));

          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          controller.dispose();
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test(
      'T5: static Web-safe & redline guard on studio_desktop_shell_app.dart and shell_panel_host.dart',
      () {
        final forbidden = <RegExp>[
          RegExp(r"import\s+'dart:io'"),
          RegExp(r"import\s+'dart:ffi'"),
          RegExp(r"import\s+'dart:isolate'"),
          RegExp(r"import\s+'dart:html'"),
          RegExp(r"package:studio_sdk/studio_sdk\.dart"),
          RegExp(r'\bsyncLock\b'),
        ];

        for (final path in const <String>[
          'lib/studio_desktop_shell_app.dart',
          'lib/shell_panel_host.dart',
        ]) {
          final source = File(path).readAsStringSync();
          for (final pattern in forbidden) {
            expect(
              pattern.hasMatch(source),
              isFalse,
              reason: '$path must not match forbidden pattern $pattern',
            );
          }
          expect(
            source.contains('crossDeviceLiveBundleListenable'),
            isTrue,
            reason: '$path must wire crossDeviceLiveBundleListenable',
          );
          expect(
            source.contains('onResetCrossDeviceLiveTelemetry'),
            isTrue,
            reason: '$path must wire onResetCrossDeviceLiveTelemetry',
          );
        }

        // Also confirm ShellPanelControllers directly guards null listenable.
        final controllers = ShellPanelControllers(
          onResetCrossDeviceLiveTelemetry: () {},
        );
        expect(controllers.crossDeviceLiveBundleListenable, isNull);
        controllers.dispose();
      },
    );
  });
}
