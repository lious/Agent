// XD10 Batch 26 (2026-12-19):
// Main-shell read-only bridge from ComputeSessionDiagnosticsAdapter.project(...)
// through ShellPanelControllers -> DevicePairingPanel -> CrossDeviceDispatchDiagnosticsDock.
// Cloud Linux local Dart/Flutter widget test scope only; not six-platform hardware acceptance.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';

Map<String, Object?> _peerAdv({required String peerId}) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'deviceId': peerId,
  'directRtcAvailable': false,
  'hasAnyRealDeviceVerification': false,
  'platforms': const <Map<String, Object?>>[
    <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
    <String, Object?>{'lgplPolicyVerdict': 'lgplCpuFallback'},
  ],
};

void main() {
  testWidgets(
    'T1: standalone default ShellPanelControllers renders 5-domain honest non-live readiness & 3 honesty locks without fabricating peers',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      final initial = controllers.computeDiagnosticsNotifier.value;
      expect(initial.directRtcAvailable, isFalse);
      expect(initial.verifiedOnLinuxOnly, isTrue);
      expect(initial.sixPlatformHardwareVerified, isFalse);
      expect(
        initial.readinessFor(ComputeDiagnosticsDomain.sessionSchedule).state,
        ComputeDiagnosticsDataState.emptyNoPeers,
      );
      expect(
        initial.readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine).state,
        ComputeDiagnosticsDataState.notCollected,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DevicePairingPanel(
                computeScheduleListenable: controllers.computeScheduleNotifier,
                computeCoordinator: controllers.computeCoordinator,
                computeLiveDiagnosticsListenable:
                    controllers.computeLiveDiagnosticsNotifier,
                computeDiagnosticsListenable:
                    controllers.computeDiagnosticsNotifier,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.readinessCardKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsOneWidget,
      );
      for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
        expect(find.text(lock), findsWidgets);
      }
      expect(find.textContaining('emptyNoPeers'), findsWidgets);
      expect(find.textContaining('notCollected'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: coordinator peer/job mutation + updateComputeTelemetry updates computeDiagnosticsNotifier & Dock live',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final coordinator = peer_compute.ComputeSessionCoordinator(
        sessionId: 'sess-live-26',
        localRole: ComputeSessionRole.coordinator,
      );
      final controllers = ShellPanelControllers(computeCoordinator: coordinator);
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DevicePairingPanel(
                computeScheduleListenable: controllers.computeScheduleNotifier,
                computeCoordinator: controllers.computeCoordinator,
                computeLiveDiagnosticsListenable:
                    controllers.computeLiveDiagnosticsNotifier,
                computeDiagnosticsListenable:
                    controllers.computeDiagnosticsNotifier,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      final digestBefore = controllers.computeDiagnosticsNotifier.value.snapshotDigest;

      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-gpu-1'),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );
      coordinator.submitJobs(const <ComputeJobRequirement>[
        ComputeJobRequirement(
          jobId: 'job-1',
          preferHardwareLane: true,
        ),
      ]);
      controllers.refreshComputeSchedule();
      controllers.updateComputeTelemetry(
        const ComputeSessionTelemetryInputs(
          peerHeartbeats: <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(
              peerId: 'peer-gpu-1',
              lastHeartbeatMs: 9500,
            ),
          ],
          activeLeases: <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: 'job-1',
              assignedPeerId: 'peer-gpu-1',
              leasedAtMs: 9000,
            ),
          ],
          snapshotAtMs: 10000,
        ),
      );
      await tester.pumpAndSettle();

      final updated = controllers.computeDiagnosticsNotifier.value;
      expect(updated.snapshotDigest, isNot(equals(digestBefore)));
      expect(updated.onlinePeerCount, 1);
      expect(updated.queuedJobs + updated.runningJobs, 1);
      expect(
        updated.readinessFor(ComputeDiagnosticsDomain.sessionSchedule).state,
        ComputeDiagnosticsDataState.live,
      );
      expect(
        updated
            .readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine)
            .state,
        ComputeDiagnosticsDataState.live,
      );
      expect(find.textContaining(updated.snapshotDigest.substring(0, 16)), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: malformed or cross-session live event fails closed without crashing UI, retains last valid snapshot & increments rejected count',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final streamController = StreamController<Map<String, Object?>>();
      addTearDown(streamController.close);

      final coordinator = peer_compute.ComputeSessionCoordinator(
        sessionId: 'sess-alpha',
        localRole: ComputeSessionRole.coordinator,
      );
      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeLiveEvents: streamController.stream,
      );
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DevicePairingPanel(
                computeScheduleListenable: controllers.computeScheduleNotifier,
                computeCoordinator: controllers.computeCoordinator,
                computeLiveDiagnosticsListenable:
                    controllers.computeLiveDiagnosticsNotifier,
                computeDiagnosticsListenable:
                    controllers.computeDiagnosticsNotifier,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final validSessionId = controllers.computeDiagnosticsNotifier.value.sessionId;
      expect(validSessionId, 'sess-alpha');

      // Emit a valid-schema snapshot belonging to a DIFFERENT sessionId.
      streamController.add(<String, Object?>{
        'schemaVersion': 'studio.computeScheduleSnapshot.v1',
        'sessionId': 'sess-other-foreign',
        'localRole': 'coordinator',
        'executionMode': 'localFallback',
        'connectedPeerCount': 0,
        'directRtcAvailable': false,
        'verifiedOnLinuxOnly': true,
        'sixPlatformHardwareVerified': false,
        'jobs': const <Object?>[],
      });
      await tester.pumpAndSettle();

      expect(controllers.computeDiagnosticsNotifier.value.sessionId, 'sess-alpha');
      expect(controllers.rejectedComputeEventCount, greaterThanOrEqualTo(1));
      expect(controllers.lastComputeLiveError?.code, isNotNull);

      final countBeforeClear = controllers.rejectedComputeEventCount;
      controllers.clearComputeLiveError();
      await tester.pumpAndSettle();
      expect(controllers.lastComputeLiveError, isNull);
      expect(controllers.rejectedComputeEventCount, countBeforeClear);
      expect(
        controllers.computeDiagnosticsNotifier.value.rejectedLiveEventCount,
        countBeforeClear,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: inline 64-hex snapshotDigest toggle has >=48x48dp touch target and expands exact full digest without dialogs',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final coordinator = peer_compute.ComputeSessionCoordinator(
        sessionId: 'sess-digest',
        localRole: ComputeSessionRole.standalone,
      );
      final expectedSnapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CrossDeviceDispatchDiagnosticsDock(
                sessionId: expectedSnapshot.sessionId,
                localRole: expectedSnapshot.localRole,
                connectedPeerCount: expectedSnapshot.onlinePeerCount,
                diagnosticsSnapshot: expectedSnapshot,
                initiallyExpanded: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggleFinder = find.byKey(
        CrossDeviceDispatchDiagnosticsDock.digestToggleKey,
      );
      expect(toggleFinder, findsOneWidget);
      final size = tester.getSize(toggleFinder);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      // Before tap: full 64-hex digest not yet expanded.
      expect(find.text(expectedSnapshot.snapshotDigest), findsNothing);

      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      expect(find.text(expectedSnapshot.snapshotDigest), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T5: backward compatibility — StudioDesktopShellApp accepts optional computeTelemetry and works with null defaults',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const StudioDesktopShellApp(
          computeTelemetry: ComputeSessionTelemetryInputs(snapshotAtMs: 5000),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const StudioDesktopShellApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
