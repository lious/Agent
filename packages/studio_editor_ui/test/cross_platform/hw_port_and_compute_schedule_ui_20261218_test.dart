import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Future<void> _pumpLarge(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1280, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(child));
  await tester.pumpAndSettle();
}

void main() {
  group('HwCodecDiagnosticsPanel + HwPortDiagnosticsReport', () {
    testWidgets(
      'renders 4-platform HwPortDiagnosticsReport with planned maturity, LGPL verdicts, refusal codes, and handle counts',
      (tester) async {
        final controller = EditorHwCodecController();
        addTearDown(controller.dispose);
        await _pumpLarge(
          tester,
          HwCodecDiagnosticsPanel(controller: controller),
        );

        await tester.tap(find.byKey(const Key('hw-codec-diagnostics-panel')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('hw-codec-port-report-card')), findsOneWidget);
        expect(
          find.byKey(const Key('hw-codec-port-report-summary')),
          findsOneWidget,
        );
        expect(
          find.textContaining('hasAnyRealDeviceVerification: false'),
          findsOneWidget,
        );
        expect(find.textContaining('realDeviceVerified'), findsNothing);

        for (final platform in HwPortPlatform.values) {
          expect(
            find.byKey(Key('hw-codec-port-row-${platform.name}')),
            findsOneWidget,
          );
          expect(
            find.byKey(Key('hw-codec-port-maturity-${platform.name}')),
            findsOneWidget,
          );
          expect(
            find.byKey(Key('hw-codec-port-verdict-${platform.name}')),
            findsOneWidget,
          );
        }

        // Default GPL-tainted simulated inventory under LGPL-only gate -> gplForbidden + refusal code.
        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-verdict-linux')),
            matching: find.textContaining('gplForbidden'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-row-linux')),
            matching: find.textContaining(hwCodecGplForbidden),
          ),
          findsOneWidget,
        );
        // Existing exact-text error tile must still match exactly once.
        expect(find.text('HW_CODEC_GPL_FORBIDDEN'), findsOneWidget);

        // Interactive platform button meets >= 48x48 dp touch target.
        final linuxBtnSize = tester.getSize(
          find.byKey(const Key('hw-codec-platform-linux')),
        );
        expect(linuxBtnSize.width, greaterThanOrEqualTo(48));
        expect(linuxBtnSize.height, greaterThanOrEqualTo(48));
      },
    );

    testWidgets(
      'renders injected HwPortDiagnosticsReport with contractVerifiedLinuxOnly and LGPL-clean verdicts',
      (tester) async {
        final controller = EditorHwCodecController(
          probe: const SimulatedHwCodecProbeDelegate(gplTainted: false),
        );
        addTearDown(controller.dispose);
        final customReport = HwPortDiagnosticsReport(
          platforms: const [
            HwPortPlatformStatus(
              platform: HwPortPlatform.apple,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: HwLgplPolicyVerdict.notProbed,
              activeHandles: 0,
            ),
            HwPortPlatformStatus(
              platform: HwPortPlatform.android,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: HwLgplPolicyVerdict.codecNotAvailable,
              activeHandles: 0,
              refusalCode: hwCodecNotAvailable,
            ),
            HwPortPlatformStatus(
              platform: HwPortPlatform.windows,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: HwLgplPolicyVerdict.lgplCpuFallback,
              activeHandles: 1,
              selectedEncoder: 'libopenh264',
              fallbackReason: 'Explicit CPU copy path',
            ),
            HwPortPlatformStatus(
              platform: HwPortPlatform.linux,
              maturity: HwPortMaturity.contractVerifiedLinuxOnly,
              lgplPolicyVerdict: HwLgplPolicyVerdict.lgplHardware,
              activeHandles: 2,
              doubleReleaseAttempts: 1,
              selectedEncoder: 'h264_vaapi',
            ),
          ],
        );

        await _pumpLarge(
          tester,
          HwCodecDiagnosticsPanel(
            controller: controller,
            portReport: customReport,
          ),
        );
        await tester.tap(find.byKey(const Key('hw-codec-diagnostics-panel')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-maturity-linux')),
            matching: find.textContaining('contractVerifiedLinuxOnly'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-verdict-linux')),
            matching: find.textContaining('lgplHardware'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-row-android')),
            matching: find.textContaining(hwCodecNotAvailable),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-report-summary')),
            matching: find.textContaining('activeHandles: 3'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hw-codec-port-report-summary')),
            matching: find.textContaining('doubleReleaseAttempts: 1'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('realDeviceVerified'), findsNothing);
      },
    );
  });

  group('ComputeScheduleStatusCard + DevicePairingPanel + Shell wiring', () {
    testWidgets(
      'ComputeScheduleStatusCard renders peerOffload, job counts, constant RTC policy notice, and zero RTC retry buttons',
      (tester) async {
        final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-xd10-offload',
          localRole: ComputeSessionRole.coordinator,
          connectedPeerCount: 2,
          availableRemoteWorkerCount: 2,
          jobs: const [
            ComputeScheduledJobView(
              jobId: 'j1',
              state: ComputeJobState.queued,
            ),
            ComputeScheduledJobView(
              jobId: 'j2',
              state: ComputeJobState.running,
              assignedPeerId: 'peer-a',
            ),
            ComputeScheduledJobView(
              jobId: 'j3',
              state: ComputeJobState.completed,
              assignedPeerId: 'peer-b',
            ),
            ComputeScheduledJobView(
              jobId: 'j4',
              state: ComputeJobState.cancelled,
            ),
          ],
        );

        await _pumpLarge(
          tester,
          ComputeScheduleStatusCard(snapshot: snapshot),
        );

        expect(
          find.byKey(const Key('compute-schedule-status-card')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-execution-mode')),
            matching: find.textContaining('peerOffload'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('compute-schedule-fallback-reason')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-job-counts')),
            matching: find.textContaining('1'),
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-rtc-policy')),
            matching: find.textContaining(
              ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
            ),
          ),
          findsOneWidget,
        );
        // Never render any fake direct-RTC retry/bypass buttons.
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byType(TextButton), findsNothing);
        expect(find.byType(FilledButton), findsNothing);
        expect(find.byType(IconButton), findsNothing);
      },
    );

    testWidgets(
      'ComputeScheduleStatusCard renders localFallback with fallbackReason and constant RTC policy notice',
      (tester) async {
        final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-xd10-fallback',
          localRole: ComputeSessionRole.coordinator,
          connectedPeerCount: 0,
          jobs: const [],
        );

        await _pumpLarge(
          tester,
          ComputeScheduleStatusCard(snapshot: snapshot),
        );

        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-execution-mode')),
            matching: find.textContaining('localFallback'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-fallback-reason')),
            matching: find.textContaining('No peer devices connected'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('compute-schedule-rtc-policy')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'DevicePairingPanel renders default standalone ComputeScheduleStatusCard when omitted',
      (tester) async {
        await _pumpLarge(tester, const DevicePairingPanel());

        expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
        expect(
          find.byKey(const Key('compute-schedule-status-card')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-execution-mode')),
            matching: find.textContaining('localFallback'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('compute-schedule-rtc-policy')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'StudioDesktopShellApp threads injected ComputeSessionScheduleSnapshot into DevicePairingPanel',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final injected = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-shell-wired',
          localRole: ComputeSessionRole.coordinator,
          connectedPeerCount: 1,
          availableRemoteWorkerCount: 1,
          jobs: const [
            ComputeScheduledJobView(
              jobId: 'job-shell-1',
              state: ComputeJobState.running,
              assignedPeerId: 'peer-linux-worker',
            ),
          ],
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            drafts: CreationDraftsController(seed: const []),
            initialWidth: 1280,
            computeSchedule: injected,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('creation-hub-handoff')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings-entry-devicePairing')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('compute-schedule-status-card')),
          findsOneWidget,
        );
        expect(find.textContaining('sess-shell-wired'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('compute-schedule-execution-mode')),
            matching: find.textContaining('peerOffload'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('compute-schedule-rtc-policy')),
          findsOneWidget,
        );
      },
    );
  });
}
