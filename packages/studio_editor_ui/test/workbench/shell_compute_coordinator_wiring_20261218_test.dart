import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;

Map<String, Object?> _peerAdvertisement({
  required String peerId,
  bool hasHw = true,
  bool gplBlocked = false,
}) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'deviceId': peerId,
  'directRtcAvailable': false,
  'hasAnyRealDeviceVerification': false,
  'platforms': <Object?>[
    if (gplBlocked)
      <String, Object?>{'platform': 'linux', 'lgplPolicyVerdict': 'gplForbidden'}
    else if (hasHw)
      <String, Object?>{'platform': 'linux', 'lgplPolicyVerdict': 'lgplHardware'}
    else
      <String, Object?>{'platform': 'linux', 'lgplPolicyVerdict': 'lgplCpuFallback'},
  ],
};

void main() {
  group('StudioDesktopShellApp ComputeSessionCoordinator wiring (P0 UI Batch 5 Slice 2)', () {
    testWidgets(
      'live coordinator reflects peer advertisement, job submit, terminal reclamation, and peer offline fallback inside DevicePairingPanel with directRtcAvailable == false',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final coordinator = peer_compute.ComputeSessionCoordinator(
          sessionId: 'sess-live-ui-5',
          localRole: ComputeSessionRole.coordinator,
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.hub,
            initialWidth: 1440,
            computeCoordinator: coordinator,
          ),
        );
        await tester.pumpAndSettle();

        final state = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        expect(state.computeCoordinator.directRtcAvailable, isFalse);

        // Open Settings -> Device Pairing panel in-place.
        state.openSettings(StudioFeatureEntry.devicePairing);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
        expect(
          find.byKey(const Key('compute-schedule-status-card')),
          findsOneWidget,
        );
        // Initially standalone / 0 peers, direct RTC unavailable.
        expect(find.textContaining('RTC'), findsWidgets);

        // 1) Ingest peer capability advertisement + submit job -> live UI updates.
        coordinator.ingestPeerAdvertisement(
          _peerAdvertisement(peerId: 'peer-linux-a'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );
        coordinator.submitJobs([
          const ComputeJobRequirement(
            jobId: 'job-proxy-1',
            preferHardwareLane: true,
          ),
        ]);
        state.refreshComputeSchedule();
        await tester.pumpAndSettle();

        expect(find.text('peerOffload · 跨设备协同分担'), findsOneWidget);
        expect(find.textContaining('已连节点: 1 · 可用远端工作节点: 1'), findsOneWidget);
        expect(state.computeCoordinator.toScheduleSnapshot().directRtcAvailable, isFalse);

        // 2) Transition job to running -> completed (reclaims slot).
        coordinator.transitionJobState(
          jobId: 'job-proxy-1',
          nextState: ComputeJobState.running,
        );
        coordinator.transitionJobState(
          jobId: 'job-proxy-1',
          nextState: ComputeJobState.completed,
        );
        // Submit a second job, then mark peer offline -> honest local fallback.
        coordinator.submitJobs([
          const ComputeJobRequirement(
            jobId: 'job-proxy-2',
            preferHardwareLane: true,
          ),
        ]);
        coordinator.markPeerOffline('peer-linux-a');
        state.refreshComputeSchedule();
        await tester.pumpAndSettle();

        expect(coordinator.directRtcAvailable, isFalse);
        expect(
          coordinator.toScheduleSnapshot().directRtcAvailable,
          isFalse,
        );
        expect(find.text('localFallback · 本机回退执行'), findsOneWidget);
        expect(find.textContaining('已连节点: 0 · 可用远端工作节点: 0'), findsOneWidget);
        final finalSnap = state.computeCoordinator.toScheduleSnapshot();
        expect(finalSnap.directRtcAvailable, isFalse);
        expect(finalSnap.completedJobs, 1);
        expect(finalSnap.isPeerOffload, isFalse);
        expect(find.text('已完成: 1'), findsOneWidget);
      },
    );

    testWidgets(
      'preserves backward compatibility when static computeSchedule override is passed',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final staticSnap = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-static-override',
          localRole: ComputeSessionRole.standalone,
          connectedPeerCount: 0,
          jobs: const [],
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.hub,
            initialWidth: 1440,
            computeSchedule: staticSnap,
          ),
        );
        await tester.pumpAndSettle();

        final state = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        state.openSettings(StudioFeatureEntry.devicePairing);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('compute-schedule-status-card')),
          findsOneWidget,
        );
        expect(find.textContaining('sess-static-override'), findsWidgets);
      },
    );
  });
}
