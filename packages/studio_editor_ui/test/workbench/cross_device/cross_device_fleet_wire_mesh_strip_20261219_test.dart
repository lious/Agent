import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
import 'package:studio_peer_ui/compute_session_fleet_wire_mesh.dart';
import 'package:studio_peer_ui/compute_session_telemetry_emitter.dart';

ComputeSessionFleetLiveTransportBridge _makeBridge({
  required String sessionId,
  required String localPeerId,
  ComputeSessionRole role = ComputeSessionRole.coordinator,
}) {
  final coord = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: role,
  );
  final emitter = ComputeSessionTelemetryEmitter();
  emitter.emitTelemetry(
    const ComputeSessionTelemetryInputs(snapshotAtMs: 1766112001000),
  );
  return ComputeSessionFleetLiveTransportBridge(
    coordinator: coord,
    localPeerId: localPeerId,
    telemetryEmitter: emitter,
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    ),
  );
}

void main() {
  group('UI Batch 43: ComputeSessionFleetWireMesh inline strip & dock', () {
    testWidgets(
      'T1: renders wireMesh topology, isolated peers, partitioned/held routes, reordered flush count, >=48dp toggle, and zero Dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const sessionId = 'sess-ui43-t1';
        final bA = _makeBridge(sessionId: sessionId, localPeerId: 'node-a');
        final bB = _makeBridge(
          sessionId: sessionId,
          localPeerId: 'node-b',
          role: ComputeSessionRole.worker,
        );
        final bC = _makeBridge(
          sessionId: sessionId,
          localPeerId: 'node-c',
          role: ComputeSessionRole.worker,
        );
        final mesh = ComputeSessionFleetWireMesh(
          sessionId: sessionId,
          maxHeldPerRoute: 4,
        );
        addTearDown(() => tester.runAsync(() async {
          await mesh.close();
          await bA.close();
          await bB.close();
          await bC.close();
        }));

        mesh.attachPeer(bA);
        mesh.attachPeer(bB);
        mesh.attachPeer(bC);

        mesh.isolatePeer('node-c');
        mesh.partitionRoute('node-a', 'node-b');
        mesh.setRouteHoldQueue('node-b', 'node-a', true);

        bA.publishLocalDiagnostics(emittedAtMs: 1766112010000);
        bB.publishLocalDiagnostics(emittedAtMs: 1766112011000);
        bB.publishLocalDiagnostics(emittedAtMs: 1766112012000);
        await Future<void>.microtask(() {});
        await Future<void>.microtask(() {});

        mesh.flushHeldRoute('node-b', 'node-a', reverseOrder: true);
        // Re-hold one more frame so heldRoutes & heldFrameCount are both visible.
        bB.publishLocalDiagnostics(emittedAtMs: 1766112013000);
        await Future<void>.microtask(() {});

        final snap = bA.runCycle(evaluatedAtMs: 1766112015000)!;

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: snap.summary,
              wireMesh: mesh,
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.wireMeshSectionKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);

        final toggleFinder = find.byKey(
          CrossDeviceFleetDiagnosticsStrip.wireMeshToggleKey,
        );
        expect(toggleFinder, findsOneWidget);
        final toggleSize = tester.getSize(toggleFinder);
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          find.textContaining(mesh.meshDigest.substring(0, 12)),
          findsOneWidget,
        );
        expect(find.textContaining('故障注入中'), findsOneWidget);
        expect(find.textContaining('node-c'), findsAtLeastNWidgets(1));
        expect(find.textContaining('已隔离'), findsAtLeastNWidgets(1));
        expect(find.textContaining('node-a → node-b'), findsOneWidget);
        expect(find.textContaining('node-b → node-a'), findsOneWidget);
        expect(find.textContaining('乱序冲刷 2'), findsAtLeastNWidgets(1));
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T2: strictly read-only on wireMesh, preserves external lifecycle on dispose, and reflects closed state cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const sessionId = 'sess-ui43-t2';
        final bA = _makeBridge(sessionId: sessionId, localPeerId: 'node-a');
        final bB = _makeBridge(
          sessionId: sessionId,
          localPeerId: 'node-b',
          role: ComputeSessionRole.worker,
        );
        final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
        addTearDown(() => tester.runAsync(() async {
          await mesh.close();
          await bA.close();
          await bB.close();
        }));

        mesh.attachPeer(bA);
        mesh.attachPeer(bB);
        final beforeDigest = mesh.meshDigest;

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              wireMesh: mesh,
              initiallyWireMeshExpanded: true,
            ),
          ),
        );

        expect(find.textContaining('路由正常'), findsOneWidget);
        expect(mesh.meshDigest, beforeDigest);
        expect(mesh.isClosed, isFalse);

        // Dispose must not close or mutate external wireMesh.
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        expect(mesh.isClosed, isFalse);
        expect(mesh.attachedPeerIds, ['node-a', 'node-b']);

        // Close externally and re-mount to verify closed state badge.
        await tester.runAsync(() => mesh.close());
        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              wireMesh: mesh,
              initiallyWireMeshExpanded: true,
            ),
          ),
        );
        expect(find.textContaining('已关闭'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Dock wires wireMesh standalone while keeping honest empty state, supportedStripCount == 11, and 3 honesty locks',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);

        await tester.pumpWidget(
          _wrap(
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-ui43-t3',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(),
            ),
          ),
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.wireMeshSectionKey),
          findsNothing,
        );

        const sessionId = 'sess-ui43-t3';
        final bA = _makeBridge(sessionId: sessionId, localPeerId: 'node-a');
        final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
        addTearDown(() => tester.runAsync(() async {
          await mesh.close();
          await bA.close();
        }));
        mesh.attachPeer(bA);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: sessionId,
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 1,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(wireMesh: mesh),
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.wireMeshSectionKey),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsAtLeastNWidgets(1));
        expect(find.text('仅限云端 Linux 本机验证'), findsAtLeastNWidgets(1));
        expect(find.text('未完成六端真机验收'), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'T4: compact phone viewport (390x844) has zero overflow and >=48dp toggle target',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const sessionId = 'sess-ui43-t4';
        final bA = _makeBridge(
          sessionId: sessionId,
          localPeerId: 'node-phone-alpha',
        );
        final bB = _makeBridge(
          sessionId: sessionId,
          localPeerId: 'node-phone-beta',
          role: ComputeSessionRole.worker,
        );
        final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
        addTearDown(() => tester.runAsync(() async {
          await mesh.close();
          await bA.close();
          await bB.close();
        }));

        mesh.attachPeer(bA);
        mesh.attachPeer(bB);
        mesh.partitionRoute('node-phone-alpha', 'node-phone-beta');
        mesh.setRouteHoldQueue('node-phone-beta', 'node-phone-alpha', true);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              wireMesh: mesh,
              initiallyWireMeshExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggleSize = tester.getSize(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.wireMeshToggleKey),
        );
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
