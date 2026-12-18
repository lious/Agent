// P0-A UI Batch 26 (2026-12-19):
// Main-shell inline diagnostics / delivery / cross-device dispatch docks
// mounted into ProfessionalInspector ('动态字幕', '混音') and DevicePairingPanel.
// Cloud Linux widget test scope only; not six-platform hardware acceptance.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

doc.ProjectDocument _emptyDoc() => doc.ProjectDocument.empty(
      namespace: Namespace('studio', 'test', 'batch26'),
      projectId: 'batch26-doc',
      title: 'Batch 26',
    );

void main() {
  testWidgets(
    'T1: ProfessionalInspector 动态字幕 mounts CaptionDeliveryDiagnosticsDock with honest empty state and real data rendering',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '动态字幕',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionDeliveryDiagnosticsDock.dockKey),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(
        find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionDeliveryDiagnosticsDock.emptyStateKey),
        findsOneWidget,
      );
      expect(find.textContaining('外挂字幕零烧录'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Re-pump with real document bound to caption delivery diagnostics.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '动态字幕',
              captionDeliveryDiagnostics: CaptionDeliveryDiagnosticsData(
                bundleDocument: _emptyDoc(),
                roundtripDocument: _emptyDoc(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(
        find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionDeliveryDiagnosticsDock.emptyStateKey),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: ProfessionalInspector 混音 mounts AudioDiagnosticsDock with honest uncollected state and real sample rendering',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '混音',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(AudioDiagnosticsDock.dockKey), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(AudioDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(find.byKey(AudioDiagnosticsDock.toggleHeaderKey));
      await tester.pumpAndSettle();

      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
      expect(find.textContaining('未采集本机音频诊断样本'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '混音',
              audioDiagnostics: const AudioDiagnosticsBundleData(
                underrunSamples: <I023PulsePhaseSample>[
                  I023PulsePhaseSample(
                    phase: I023PulseLifecyclePhase.startup,
                    timestampMs: 1000,
                    underflowCount: 0,
                    presentedFrames: 4800,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(AudioDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(find.byKey(AudioDiagnosticsDock.toggleHeaderKey));
      await tester.pumpAndSettle();

      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: DevicePairingPanel mounts CrossDeviceDispatchDiagnosticsDock with 3 non-dismissible honesty locks and standalone empty state',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DevicePairingPanel(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey),
        findsOneWidget,
      );
      expect(find.text('直接 RTC 不可用（托管网络策略）'), findsWidgets);
      expect(find.text('仅限云端 Linux 本机验证'), findsWidgets);
      expect(find.text('未完成六端真机验收'), findsWidgets);

      await tester.ensureVisible(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      final peer = ComputePeerCapabilityProfile(
        peerId: 'peer-linux-1',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: false,
        hasLgplCpuLane: true,
        maxConcurrentJobs: 2,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DevicePairingPanel(
                crossDeviceDiagnostics: CrossDeviceDiagnosticsData(
                  partitionRequest: const ComputeWorkloadPartitionRequest(
                    workloadId: 'wl-1',
                    kind: ComputeWorkloadKind.proxyTranscode,
                    totalDurationUs: 10000000,
                    targetChunkDurationUs: 5000000,
                  ),
                  peers: <ComputePeerCapabilityProfile>[peer],
                  initialRole: ComputeSessionRole.coordinator,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4 & T5: StudioDesktopShellApp optional passthrough, 26-strip coverage, EditingBayTokens & >=48dp touch targets',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      expect(CaptionDeliveryDiagnosticsDock.supportedStripCount, 9);
      expect(AudioDiagnosticsDock.supportedStripCount, 6);
      expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);
      expect(
        CaptionDeliveryDiagnosticsDock.supportedStripCount +
            AudioDiagnosticsDock.supportedStripCount +
            CrossDeviceDispatchDiagnosticsDock.supportedStripCount,
        26,
      );

      // Verify StudioDesktopShellApp accepts optional diagnostics passthroughs.
      const shell = StudioDesktopShellApp(
        captionDeliveryDiagnostics: null,
        audioDiagnostics: null,
        crossDeviceDiagnostics: null,
      );
      expect(shell.captionDeliveryDiagnostics, isNull);
      expect(shell.audioDiagnostics, isNull);
      expect(shell.crossDeviceDiagnostics, isNull);

      // Verify >= 48dp touch targets and EditingBayTokens surface styling.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  CaptionDeliveryDiagnosticsDock(),
                  AudioDiagnosticsDock(),
                  CrossDeviceDispatchDiagnosticsDock(
                    sessionId: 'local-standalone',
                    localRole: ComputeSessionRole.standalone,
                    connectedPeerCount: 0,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final headerKey in const <Key>[
        CaptionDeliveryDiagnosticsDock.toggleHeaderKey,
        AudioDiagnosticsDock.toggleHeaderKey,
        CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey,
      ]) {
        final size = tester.getSize(find.byKey(headerKey));
        expect(size.height, greaterThanOrEqualTo(48.0));
        expect(size.width, greaterThanOrEqualTo(48.0));
      }

      for (final dockKey in const <Key>[
        CaptionDeliveryDiagnosticsDock.dockKey,
        AudioDiagnosticsDock.dockKey,
        CrossDeviceDispatchDiagnosticsDock.dockKey,
      ]) {
        final dockContainer = tester.widget<Container>(find.byKey(dockKey));
        final decoration = dockContainer.decoration as BoxDecoration?;
        expect(decoration?.color, const Color(EditingBayTokens.canvas));
      }
      expect(tester.takeException(), isNull);
    },
  );
}
