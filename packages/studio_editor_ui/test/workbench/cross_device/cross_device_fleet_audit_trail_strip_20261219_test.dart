import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_fleet_audit_trail.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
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
  group('UI Batch 42: ComputeSessionFleetAuditTrail inline strip & dock', () {
    testWidgets(
      'T1: renders auditTrail inline with >=48dp toggle, trailDigest prefix, entry deltas, and zero Dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final bridge = _makeBridge(
          sessionId: 'sess-ui42-t1',
          localPeerId: 'node-coord-1',
        );
        addTearDown(() async => bridge.close());

        final trail = ComputeSessionFleetAuditTrail(
          sessionId: 'sess-ui42-t1',
          maxEntries: 8,
        );
        addTearDown(() async => trail.close());

        final snap1 = bridge.runCycle(evaluatedAtMs: 1766112010000)!;
        trail.recordSnapshot(snap1);
        await bridge.closeReceiver();
        final snap2 = bridge.runCycle(evaluatedAtMs: 1766112020000)!;
        trail.recordSnapshot(snap2);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: snap2.summary,
              auditTrail: trail,
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.auditTrailSectionKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);

        final toggleFinder = find.byKey(
          CrossDeviceFleetDiagnosticsStrip.auditTrailToggleKey,
        );
        expect(toggleFinder, findsOneWidget);
        final toggleSize = tester.getSize(toggleFinder);
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));

        // Expand inline audit history
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          find.textContaining(trail.trailDigest.substring(0, 12)),
          findsOneWidget,
        );
        expect(find.textContaining('2 / 8'), findsOneWidget);
        expect(find.textContaining('基线'), findsOneWidget);
        expect(find.textContaining('接收端关闭跃迁'), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T2: passively subscribes to onEntryRecorded, reflects session mismatch + new cycle, and cleanly unsubscribes on dispose without closing external trail',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final bridge = _makeBridge(
          sessionId: 'sess-ui42-t2',
          localPeerId: 'node-coord-2',
        );
        addTearDown(() async => bridge.close());

        final foreignBridge = _makeBridge(
          sessionId: 'sess-foreign-other',
          localPeerId: 'node-foreign',
        );
        addTearDown(() async => foreignBridge.close());

        final trail = ComputeSessionFleetAuditTrail(
          sessionId: 'sess-ui42-t2',
          maxEntries: 8,
        );
        addTearDown(() async => trail.close());

        final snap1 = bridge.runCycle(evaluatedAtMs: 1766112010000)!;
        trail.recordSnapshot(snap1);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: snap1.summary,
              auditTrail: trail,
              initiallyAuditTrailExpanded: true,
            ),
          ),
        );

        expect(find.textContaining('1 / 8'), findsOneWidget);

        // Reject a cross-session snapshot, then record a valid cycle to trigger onEntryRecorded.
        final foreignSnap = foreignBridge.runCycle(evaluatedAtMs: 1766112015000)!;
        expect(trail.recordSnapshot(foreignSnap), isNull);
        final snap2 = bridge.runCycle(evaluatedAtMs: 1766112020000)!;
        trail.recordSnapshot(snap2);
        await tester.pump();

        expect(find.textContaining('2 / 8'), findsOneWidget);
        expect(find.textContaining('跨会话拒绝 1'), findsOneWidget);

        // Dispose widget: external trail must remain open and safe to receive further entries.
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        expect(trail.isClosed, isFalse);

        final snap3 = bridge.runCycle(evaluatedAtMs: 1766112030000)!;
        trail.recordSnapshot(snap3);
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Dock wires auditTrail standalone while preserving honest empty state and 3 honesty locks',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Empty dock stays honest empty.
        await tester.pumpWidget(
          _wrap(
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-ui42-t3',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(),
            ),
          ),
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.auditTrailSectionKey),
          findsNothing,
        );

        final bridge = _makeBridge(
          sessionId: 'sess-ui42-t3',
          localPeerId: 'node-coord-3',
        );
        addTearDown(() async => bridge.close());

        final trail = ComputeSessionFleetAuditTrail(
          sessionId: 'sess-ui42-t3',
          maxEntries: 8,
        );
        addTearDown(() async => trail.close());

        final snap1 = bridge.runCycle(evaluatedAtMs: 1766112010000)!;
        trail.recordSnapshot(snap1);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-ui42-t3',
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 1,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(auditTrail: trail),
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.auditTrailSectionKey),
          findsOneWidget,
        );
        expect(
          find.text('直接 RTC 不可用（托管网络策略）'),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.text('仅限云端 Linux 本机验证'),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.text('未完成六端真机验收'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets(
      'T4: compact phone viewport (390x844) has zero overflow and >=48dp toggle target',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final bridge = _makeBridge(
          sessionId: 'sess-ui42-t4',
          localPeerId: 'node-phone-narrow',
        );
        addTearDown(() async => bridge.close());

        final trail = ComputeSessionFleetAuditTrail(
          sessionId: 'sess-ui42-t4',
          maxEntries: 4,
        );
        addTearDown(() async => trail.close());

        for (var i = 0; i < 5; i++) {
          final snap = bridge.runCycle(evaluatedAtMs: 1766112010000 + i * 1000)!;
          trail.recordSnapshot(snap);
        }

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: trail.entries.last.snapshot.summary,
              auditTrail: trail,
              initiallyAuditTrailExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggleSize = tester.getSize(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.auditTrailToggleKey),
        );
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));
        expect(find.textContaining('已淘汰 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
