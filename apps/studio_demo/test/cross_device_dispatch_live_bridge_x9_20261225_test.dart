import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/cross_device_dispatch_live_bridge.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

List<ComputePeerCapabilityProfile> _samplePeers() => const [
  ComputePeerCapabilityProfile(
    peerId: 'peer-linux-a',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: false,
    hasLgplCpuLane: true,
    activeJobs: 0,
    maxConcurrentJobs: 2,
  ),
  ComputePeerCapabilityProfile(
    peerId: 'peer-mac-b',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    activeJobs: 0,
    maxConcurrentJobs: 3,
  ),
];

ComputeSessionTelemetryInputs _validTelemetry({
  int snapshotAtMs = 5000,
  String workloadId = 'wl-x9',
}) {
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'x9-demo-session-1',
    localRole: ComputeSessionRole.coordinator,
    peers: _samplePeers(),
    request: ComputeWorkloadPartitionRequest(
      workloadId: workloadId,
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
    ),
  );
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  return ComputeSessionTelemetryInputs(
    snapshotAtMs: snapshotAtMs,
    activePartitionPlan: plan,
    activeAssemblyReport: assembler.buildReport(),
  );
}

void main() {
  group('Slice X9: apps/studio_demo CrossDeviceDispatchLiveBridge', () {
    test(
      'T1: desktop bridge publishes live telemetry, enforces all 4 honesty locks, and resets to standalone empty state',
      () {
        final bridge = CrossDeviceDispatchLiveBridge(
          sessionId: 'x9-demo-session-1',
          isWebHost: false,
        );
        addTearDown(bridge.dispose);

        expect(bridge.isWebHost, isFalse);
        expect(bridge.isDisposed, isFalse);
        expect(bridge.bundleListenable.value, isNull);
        expect(bridge.acceptedUpdateCount, 0);
        expect(bridge.rejectedUpdateCount, 0);
        expect(bridge.directRtcAvailable, isFalse);
        expect(bridge.sixPlatformVerified, isFalse);
        expect(bridge.previewExportConsistent, isFalse);
        expect(bridge.verifiedOnLinuxOnly, isTrue);

        final ok = bridge.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _validTelemetry(),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(ok, isTrue);
        expect(bridge.acceptedUpdateCount, 1);
        expect(bridge.rejectedUpdateCount, 0);
        expect(bridge.lastErrorCode, isNull);
        expect(bridge.bundleListenable.value, isNotNull);
        expect(bridge.bundleListenable.value!.data, isNotNull);

        bridge.resetLiveTelemetry();
        expect(bridge.bundleListenable.value, isNull);
        expect(bridge.directRtcAvailable, isFalse);
        expect(bridge.sixPlatformVerified, isFalse);
        expect(bridge.previewExportConsistent, isFalse);
        expect(bridge.verifiedOnLinuxOnly, isTrue);
      },
    );

    test(
      'T2: Web host fails closed with WEB_HOST_LOCAL_MESH_UNAVAILABLE without fabricating peers or bundles',
      () {
        final bridge = CrossDeviceDispatchLiveBridge(
          sessionId: 'x9-web-session',
          isWebHost: true,
        );
        addTearDown(bridge.dispose);

        final published = bridge.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _validTelemetry(),
          localRole: ComputeSessionRole.coordinator,
        );
        expect(published, isFalse);
        expect(bridge.lastErrorCode, 'WEB_HOST_LOCAL_MESH_UNAVAILABLE');
        expect(bridge.rejectedUpdateCount, 1);
        expect(bridge.acceptedUpdateCount, 0);
        expect(bridge.bundleListenable.value, isNull);

        final streamController =
            StreamController<ComputeSessionTelemetryInputs?>.broadcast();
        addTearDown(streamController.close);
        final attached = bridge.attachTelemetryStream(
          streamController.stream,
          peersProvider: _samplePeers,
        );
        expect(attached, isFalse);
        expect(bridge.lastErrorCode, 'WEB_HOST_LOCAL_MESH_UNAVAILABLE');
        expect(bridge.rejectedUpdateCount, 2);
        expect(bridge.directRtcAvailable, isFalse);
      },
    );

    test(
      'T3: attachTelemetryStream propagates live updates, contains stream errors, and cleans up idempotently on dispose',
      () async {
        final bridge = CrossDeviceDispatchLiveBridge(
          sessionId: 'x9-stream-session',
          isWebHost: false,
        );
        final streamController =
            StreamController<ComputeSessionTelemetryInputs?>.broadcast();
        addTearDown(streamController.close);

        final attached = bridge.attachTelemetryStream(
          streamController.stream,
          peersProvider: _samplePeers,
          roleProvider: () => ComputeSessionRole.coordinator,
        );
        expect(attached, isTrue);

        streamController.add(_validTelemetry(snapshotAtMs: 7000));
        await Future<void>.delayed(Duration.zero);
        expect(bridge.acceptedUpdateCount, 1);
        expect(bridge.bundleListenable.value, isNotNull);

        streamController.addError(StateError('simulated transport drop'));
        await Future<void>.delayed(Duration.zero);
        expect(bridge.rejectedUpdateCount, 1);
        expect(bridge.lastErrorCode, 'STREAM_ERROR');
        expect(bridge.bundleListenable.value, isNotNull);

        bridge.dispose();
        bridge.dispose(); // idempotent
        expect(bridge.isDisposed, isTrue);
        expect(
          bridge.publishTelemetry(
            peers: _samplePeers(),
            telemetry: _validTelemetry(),
          ),
          isFalse,
        );
        expect(bridge.lastErrorCode, 'BRIDGE_DISPOSED');
      },
    );

    testWidgets(
      'T4: StudioDesktopShellApp live end-to-end updates DevicePairingPanel / CrossDeviceDispatchDiagnosticsDock and resets cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = CrossDeviceDispatchLiveBridge(
          sessionId: 'x9-shell-e2e',
          isWebHost: false,
        );
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            crossDeviceLiveBundleListenable: bridge.bundleListenable,
            onResetCrossDeviceLiveTelemetry: bridge.resetLiveTelemetry,
          ),
        );
        await tester.pumpAndSettle();

        final shellState = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        shellState.openSettings(StudioFeatureEntry.devicePairing);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);

        final toggleFinder = find.byKey(
          CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey,
        );
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
          findsNothing,
        );

        bridge.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _validTelemetry(snapshotAtMs: 9000),
          localRole: ComputeSessionRole.coordinator,
        );
        await tester.pumpAndSettle();
        final resetBtn = find.byKey(
          CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey,
        );
        expect(resetBtn, findsOneWidget);

        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(bridge.bundleListenable.value, isNull);
        expect(resetBtn, findsNothing);
      },
    );

    test(
      'T5: empty or null telemetry fails closed without mutating existing live state',
      () {
        final bridge = CrossDeviceDispatchLiveBridge(
          sessionId: 'x9-fail-closed',
          isWebHost: false,
        );
        addTearDown(bridge.dispose);

        expect(
          bridge.publishTelemetry(
            peers: _samplePeers(),
            telemetry: null,
          ),
          isFalse,
        );
        expect(bridge.lastErrorCode, 'EMPTY_TELEMETRY_OR_PEERS');
        expect(bridge.bundleListenable.value, isNull);
        expect(bridge.rejectedUpdateCount, 1);

        expect(
          bridge.publishTelemetry(
            peers: const [],
            telemetry: _validTelemetry(),
          ),
          isFalse,
        );
        expect(bridge.lastErrorCode, 'EMPTY_TELEMETRY_OR_PEERS');
        expect(bridge.bundleListenable.value, isNull);
        expect(bridge.rejectedUpdateCount, 2);
      },
    );
  });
}
