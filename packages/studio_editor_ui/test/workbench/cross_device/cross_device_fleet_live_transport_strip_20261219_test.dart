import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
import 'package:studio_peer_ui/compute_session_telemetry_emitter.dart';

ComputeSessionFleetLiveTransportBridge _makeBridge({
  required String sessionId,
  required String localPeerId,
  ComputeSessionRole role = ComputeSessionRole.coordinator,
  void Function(String frameJson)? onOutboundWireJson,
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
    onOutboundWireJson: onOutboundWireJson,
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
  group('UI Batch 40: FleetControlLoopSnapshot & FleetLiveTransportBridge strip', () {
    testWidgets(
      'T1: renders controlLoopSnapshot inline with toggle, cycle/gen/digest/quarantine cues and zero Dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final bridge = _makeBridge(
          sessionId: 'sess-ui40-t1',
          localPeerId: 'node-coord-1',
        );
        addTearDown(() async => bridge.close());

        final snapshot = bridge.runCycle(evaluatedAtMs: 1766112010000)!;

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: snapshot.summary,
              remediationPlan: snapshot.remediationPlan,
              executionReport: snapshot.executionReport,
              coordinatorSyncReport: snapshot.coordinatorSyncReport,
              controlLoopSnapshot: snapshot,
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.transportSectionKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);

        final toggle = find.byKey(
          CrossDeviceFleetDiagnosticsStrip.transportToggleKey,
        );
        expect(toggle, findsOneWidget);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(find.textContaining('Cycle #${snapshot.cycleSequence}'), findsOneWidget);
        expect(
          find.textContaining('Gen #${snapshot.receiverGeneration}'),
          findsOneWidget,
        );
        expect(
          find.textContaining(snapshot.loopDigest.substring(0, 8)),
          findsOneWidget,
        );
        expect(find.textContaining('接收端正常'), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T2: liveTransportBridge passively refreshes frame counts, decode error code, and cleans up on dispose',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final outboundB = <String>[];
        final bridgeA = _makeBridge(
          sessionId: 'sess-ui40-t2',
          localPeerId: 'node-a',
        );
        final bridgeB = _makeBridge(
          sessionId: 'sess-ui40-t2',
          localPeerId: 'node-b',
          role: ComputeSessionRole.worker,
          onOutboundWireJson: outboundB.add,
        );
        addTearDown(() async {
          await bridgeA.close();
          await bridgeB.close();
        });

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              liveTransportBridge: bridgeA,
              initiallyTransportExpanded: true,
            ),
          ),
        );

        expect(find.textContaining('node-a'), findsOneWidget);
        expect(find.textContaining('尚无控制循环快照'), findsOneWidget);

        bridgeB.publishLocalDiagnostics(emittedAtMs: 1766112002000);
        expect(outboundB, hasLength(1));
        bridgeA.publishLocalDiagnostics(emittedAtMs: 1766112002500);
        bridgeA.ingestRemoteWireJson(outboundB.first);
        bridgeA.ingestRemoteWireJson('{malformed-json');
        final snap = bridgeA.runCycle(evaluatedAtMs: 1766112003000);
        expect(snap, isNotNull);

        await tester.pumpAndSettle();

        expect(find.textContaining('Cycle #1'), findsOneWidget);
        expect(find.textContaining('已发帧 1'), findsOneWidget);
        expect(find.textContaining('入站接收 1'), findsOneWidget);
        expect(find.textContaining('入站拒绝 1'), findsOneWidget);
        expect(
          find.textContaining(bridgeA.lastInboundDecodeResult!.errorCode!),
          findsOneWidget,
        );

        // Dispose widget tree and verify subsequent bridge cycle does not throw.
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        await tester.pumpAndSettle();
        bridgeA.runCycle(evaluatedAtMs: 1766112004000);
        await tester.pump();
      },
    );

    testWidgets(
      'T3: Dock wires liveTransportBridge & controlLoopSnapshot while keeping honest empty state and 3 honesty locks',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Empty data keeps honest standalone state.
        await tester.pumpWidget(
          _wrap(
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-ui40-t3-empty',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              initiallyExpanded: true,
            ),
          ),
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.transportSectionKey),
          findsNothing,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);

        // Inject real bridge + snapshot through CrossDeviceDiagnosticsData.
        final bridge = _makeBridge(
          sessionId: 'sess-ui40-t3',
          localPeerId: 'node-dock',
        );
        addTearDown(() async => bridge.close());
        final snap = bridge.runCycle(evaluatedAtMs: 1766112020000);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-ui40-t3',
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 1,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(
                controlLoopSnapshot: snap,
                liveTransportBridge: bridge,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.stripKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.transportSectionKey),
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

        final bridge = _makeBridge(
          sessionId: 'sess-ui40-t4',
          localPeerId: 'phone-peer-01',
        );
        addTearDown(() async => bridge.close());
        bridge.publishLocalDiagnostics(emittedAtMs: 1766112030000);
        bridge.ingestRemoteWireJson('{bad');
        final snap = bridge.runCycle(evaluatedAtMs: 1766112031000);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: snap!.summary,
              controlLoopSnapshot: snap,
              liveTransportBridge: bridge,
              initiallyTransportExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggleSize = tester.getSize(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.transportToggleKey),
        );
        expect(toggleSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(toggleSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
