import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_stream_bridge.dart';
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

ComputeWorkloadPartitionPlan _buildPlan({
  String sessionId = 'sess-x6',
  String workloadId = 'wl-x6',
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

ComputeSessionTelemetryInputs _buildValidTelemetry({
  String sessionId = 'sess-x6',
  String workloadId = 'wl-x6',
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

void main() {
  group('Slice X6: CrossDeviceDispatchDiagnosticsDock live subscription', () {
    testWidgets(
      'T1: backward compatible static mode keeps default collapsed, honest empty state, and 3 permanent honesty locks',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapHost(
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-static',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
          expect(find.text(lock), findsOneWidget);
        }

        await tester.tap(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
        );
        await tester.pump();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T2: bundleListenable refreshes in place, strictly overrides static data on null, and reset button returns to honest empty state',
      (WidgetTester tester) async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-live',
          initialRole: ComputeSessionRole.standalone,
        );
        addTearDown(controller.dispose);

        final staticPlan = _buildPlan(sessionId: 'sess-live');
        final staticData = CrossDeviceDiagnosticsData(
          initialRole: ComputeSessionRole.coordinator,
          peers: <ComputePeerCapabilityProfile>[_makePeer('peer-static')],
          partitionPlan: staticPlan,
          assemblyReport: ComputeWorkloadChunkAssembler.fromPlan(
            staticPlan,
          ).buildReport(),
        );

        await tester.pumpWidget(
          _wrapHost(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-live',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              data: staticData,
              bundleListenable: controller.bundleListenable,
              onResetLiveTelemetry: controller.resetToStandalone,
              initiallyExpanded: true,
            ),
          ),
        );

        // bundleListenable is initially null -> MUST strictly override staticData.
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsNothing,
        );

        final ok = controller.publishTelemetry(
          peers: <ComputePeerCapabilityProfile>[
            _makePeer('peer-a'),
            _makePeer('peer-b'),
          ],
          telemetry: _buildValidTelemetry(sessionId: 'sess-live'),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(ok, isTrue);
        expect(controller.acceptedUpdateCount, 1);
        expect(controller.rejectedUpdateCount, 0);
        expect(controller.lastErrorCode, isNull);
        expect(controller.directRtcAvailable, isFalse);
        expect(controller.sixPlatformVerified, isFalse);
        expect(controller.previewExportConsistent, isFalse);
        expect(controller.verifiedOnLinuxOnly, isTrue);

        await tester.pump();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(find.textContaining('角色 coordinator · 在线远端节点 2'), findsOneWidget);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
        );
        await tester.pump();

        expect(controller.bundleListenable.value, isNull);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
          expect(find.text(lock), findsOneWidget);
        }
      },
    );

    testWidgets(
      'T3: attachStreamBridge reacts to ComputeSessionShellTelemetryStreamBridge snapshots and resetToStandalone',
      (WidgetTester tester) async {
        final bridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.desktopDemo,
        );
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-bridge',
          initialRole: ComputeSessionRole.coordinator,
        );
        addTearDown(() async {
          controller.dispose();
          await bridge.dispose();
        });

        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
        ];
        final attached = controller.attachStreamBridge(
          bridge,
          peers: peers,
          localRole: ComputeSessionRole.coordinator,
        );
        expect(attached, isTrue);

        await tester.pumpWidget(
          _wrapHost(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-bridge',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              bundleListenable: controller.bundleListenable,
              onResetLiveTelemetry: controller.resetToStandalone,
              initiallyExpanded: true,
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );

        final plan = _buildPlan(sessionId: 'sess-bridge');
        bridge.publishSnapshot(
          pairedPeerIds: const <String>['peer-a', 'peer-b'],
          activePartitionPlan: plan,
          activeAssemblyReport: ComputeWorkloadChunkAssembler.fromPlan(
            plan,
          ).buildReport(),
          snapshotAtMs: 2500,
        );
        await tester.pump();

        expect(controller.bundleListenable.value, isNotNull);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(find.textContaining('在线远端节点 2'), findsOneWidget);

        bridge.resetToStandalone();
        await tester.pump();

        expect(controller.bundleListenable.value, isNull);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
      },
    );

    test(
      'T4: fail-closed invalid telemetry, stream onError containment, and idempotent dispose safe rejection',
      () async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-fail',
          initialRole: ComputeSessionRole.coordinator,
        );

        final peers = <ComputePeerCapabilityProfile>[_makePeer('peer-a')];
        final validOk = controller.publishTelemetry(
          peers: peers,
          telemetry: _buildValidTelemetry(sessionId: 'sess-fail'),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(validOk, isTrue);
        final previousBundle = controller.bundleListenable.value;
        expect(previousBundle, isNotNull);

        int notifications = 0;
        controller.bundleListenable.addListener(() => notifications++);

        final badOk = controller.publishTelemetry(
          peers: peers,
          telemetry: _buildValidTelemetry(
            sessionId: 'sess-fail',
            snapshotAtMs: -1,
          ),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(badOk, isFalse);
        expect(controller.rejectedUpdateCount, 1);
        expect(controller.lastErrorCode, 'INVALID_TELEMETRY');
        expect(identical(controller.bundleListenable.value, previousBundle), isTrue);
        expect(notifications, 0);

        // Stream onError containment via attachTelemetryStream.
        final rawStream = StreamController<ComputeSessionTelemetryInputs?>.broadcast();
        final attached = controller.attachTelemetryStream(
          rawStream.stream,
          peers: peers,
          localRole: ComputeSessionRole.coordinator,
        );
        expect(attached, isTrue);
        rawStream.addError(StateError('simulated stream fault'));
        await Future<void>.delayed(Duration.zero);
        expect(controller.rejectedUpdateCount, 2);
        expect(controller.lastErrorCode, 'STREAM_ERROR');
        expect(identical(controller.bundleListenable.value, previousBundle), isTrue);

        // Idempotent dispose + safe post-dispose fail-closed rejection.
        controller.dispose();
        controller.dispose();
        expect(controller.isDisposed, isTrue);

        final postDisposePublish = controller.publishTelemetry(
          peers: peers,
          telemetry: _buildValidTelemetry(sessionId: 'sess-fail'),
        );
        expect(postDisposePublish, isFalse);
        expect(controller.lastErrorCode, 'CONTROLLER_DISPOSED');

        final bridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.webShell,
        );
        expect(
          controller.attachStreamBridge(bridge, peers: peers),
          isFalse,
        );
        expect(controller.lastErrorCode, 'CONTROLLER_DISPOSED');
        controller.resetToStandalone();

        await bridge.dispose();
        await rawStream.close();
      },
    );

    testWidgets(
      'T5: three viewports (1280x800, 390x844, 844x390) zero overflow and >=48x48dp touch targets',
      (WidgetTester tester) async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-vp',
          initialRole: ComputeSessionRole.coordinator,
        );
        addTearDown(controller.dispose);

        controller.publishTelemetry(
          peers: <ComputePeerCapabilityProfile>[
            _makePeer('peer-a'),
            _makePeer('peer-b'),
          ],
          telemetry: _buildValidTelemetry(sessionId: 'sess-vp'),
          localRole: ComputeSessionRole.coordinator,
        );

        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await tester.pumpWidget(
              _wrapHost(
                CrossDeviceDispatchDiagnosticsDock(
                  sessionId: 'sess-vp',
                  localRole: ComputeSessionRole.coordinator,
                  connectedPeerCount: 2,
                  bundleListenable: controller.bundleListenable,
                  onResetLiveTelemetry: controller.resetToStandalone,
                  initiallyExpanded: true,
                ),
                size: vp,
              ),
            );
            await tester.pump();
          } finally {
            FlutterError.onError = prevOnError;
          }

          expect(
            errors,
            isEmpty,
            reason: 'Unexpected FlutterError at viewport $vp: $errors',
          );

          final headerSize = tester.getSize(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
          );
          expect(headerSize.height, greaterThanOrEqualTo(48.0));
          expect(headerSize.width, greaterThanOrEqualTo(48.0));

          final resetSize = tester.getSize(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          );
          expect(resetSize.height, greaterThanOrEqualTo(48.0));
          expect(resetSize.width, greaterThanOrEqualTo(48.0));
        }
      },
    );

    test(
      'T6: static Web-safe & redline guard on cross_device_dispatch_diagnostics_dock.dart',
      () {
        final src = File(
          'lib/cross_device_dispatch_diagnostics_dock.dart',
        ).readAsStringSync();

        final forbidden = <String>[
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
          'syncLock',
        ];
        for (final token in forbidden) {
          expect(
            src.contains(token),
            isFalse,
            reason: 'Forbidden token found in dock source: $token',
          );
        }
        expect(src.contains('EditingBayTokens'), isTrue);
      },
    );
  });
}
