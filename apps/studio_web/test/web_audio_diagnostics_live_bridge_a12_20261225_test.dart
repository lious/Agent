import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_diagnostics_host_adapter.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_web/web_audio_diagnostics_live_bridge.dart';

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _scrollToAudioDiagnosticsDock(
  WidgetTester tester,
  DesktopWorkbenchSession session,
) async {
  final compactInspector = find.byKey(
    const Key('workbench-compact-inspector-tab'),
  );
  if (compactInspector.evaluate().isNotEmpty) {
    await tester.tap(compactInspector.first);
    await tester.pumpAndSettle();
  }
  if (session.professional.inspectorTab != '混音') {
    session.professional.selectInspector('混音');
    await tester.pumpAndSettle();
  }
  final verticalScroll = find.descendant(
    of: find.byType(ProfessionalInspector),
    matching: find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ),
  );
  if (verticalScroll.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      find.byKey(AudioDiagnosticsDock.toggleHeaderKey),
      250,
      scrollable: verticalScroll.first,
      maxScrolls: 40,
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  group('Slice A12: apps/studio_web live audio diagnostics wiring', () {
    test(
      'T1: Web host fails closed on Pulse ingest, live-publishes pure-Dart V-024, resets to honest empty, and disposes idempotently',
      () {
        final bridge = WebAudioDiagnosticsLiveBridge();

        // Initial honest empty state (zero fabricated samples).
        expect(bridge.isDisposed, isFalse);
        expect(bridge.bundleListenable.value, isNull);
        expect(bridge.acceptedV024Updates, 0);
        expect(bridge.rejectedPulseIngests, 0);
        expect(bridge.lastErrorCode, isNull);

        // Permanent honesty locks.
        expect(bridge.pulseAvailableInBrowser, isFalse);
        expect(bridge.i023Closed, isFalse);
        expect(bridge.defaultExportUsesLimiter, isFalse);
        expect(bridge.v024OfficialGateFlipped, isFalse);
        expect(bridge.verifiedOnLinuxCpuOnly, isTrue);
        expect(bridge.platformReviewAccepted, isFalse);

        // PulseAudio ingest MUST always fail closed in Web host.
        final pulseAccepted = bridge.ingestPulseStatusJson(
          <String, Object?>{
            'clockSource': 'pulse-service-noninterpolated',
            'pumpPolicy': 'pulse-event-poll-max2000us',
            'presentedSample': 960,
            'underruns': 0,
            'physicalPresentationVerified': false,
          },
        );
        expect(pulseAccepted, isFalse);
        expect(bridge.rejectedPulseIngests, 1);
        expect(bridge.lastErrorCode, 'WEB_HOST_PULSE_UNAVAILABLE');
        expect(bridge.bundleListenable.value, isNull);

        // Publish real pure-Dart V-024 parity + qualification evidence.
        final parity = dsp.V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 0.25,
        );
        final qualRecords =
            AudioDiagnosticsHostAdapter.buildV024QualificationRecords(
          v024DurationSeconds: 0.25,
        );
        final published = bridge.publishV024Diagnostics(
          parityReport: parity,
          qualificationRecords: qualRecords,
        );
        expect(published, isTrue);
        expect(bridge.acceptedV024Updates, 1);
        expect(bridge.lastErrorCode, isNull);

        final liveBundle = bridge.bundleListenable.value;
        expect(liveBundle, isNotNull);
        expect(liveBundle!.underrunSamples, isNull);
        expect(liveBundle.soakRuns, isNull);
        expect(liveBundle.trendBaseline, isNull);
        expect(liveBundle.trendCandidate, isNull);
        expect(liveBundle.closureSoakReport, isNull);
        expect(liveBundle.closureTrendReport, isNull);
        expect(liveBundle.v024ParityReport, isNotNull);
        expect(liveBundle.v024QualificationRecords, hasLength(4));
        expect(liveBundle.activeStripCount, 2);

        // Deterministic JSON summary preserves all 12 permanent honesty locks.
        final evidence = jsonDecode(liveBundle.toDeterministicEvidenceJson())
            as Map<String, Object?>;
        expect(evidence['schema'], AudioDiagnosticsDock.evidenceSchemaVersion);
        expect(evidence['activeStripCount'], 2);
        final i023Locks =
            evidence['i023HonestyLocks'] as Map<String, Object?>;
        expect(i023Locks['clockSource'], 'pulse-service-noninterpolated');
        expect(i023Locks['pumpPolicy'], 'pulse-event-poll-max2000us');
        expect(i023Locks['physicalPresentationVerified'], isFalse);
        expect(i023Locks['i023Closed'], isFalse);
        expect(i023Locks['canCloseI023'], isFalse);
        expect(i023Locks['verifiedOnLinuxNullSinkOnly'], isTrue);
        expect(i023Locks['singleRunPassIsSufficient'], isFalse);
        expect(i023Locks['provesPhysicalHardwareFix'], isFalse);
        final v024Locks =
            evidence['v024HonestyLocks'] as Map<String, Object?>;
        expect(v024Locks['defaultExportUsesLimiter'], isFalse);
        expect(v024Locks['v024OfficialGateFlipped'], isFalse);
        expect(v024Locks['verifiedOnLinuxCpuOnly'], isTrue);
        expect(v024Locks['platformReviewAccepted'], isFalse);

        // Reset live capture returns immediately to honest empty state.
        bridge.resetLiveCapture();
        expect(bridge.bundleListenable.value, isNull);

        // Idempotent dispose.
        bridge.dispose();
        expect(bridge.isDisposed, isTrue);
        expect(() => bridge.dispose(), returnsNormally);
      },
    );

    testWidgets(
      'T2: StudioDesktopShellApp(pairingIsWeb: true) live-refreshes V-024 + A11 JSON summary and resets via >=48x48dp button with zero dialogs',
      (tester) async {
        await _setViewport(tester, const Size(1280, 800));
        final bridge = WebAudioDiagnosticsLiveBridge();
        addTearDown(bridge.dispose);

        String? copiedClipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<Object?, Object?>?;
            copiedClipboardText = args?['text'] as String?;
            return null;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final session = DesktopWorkbenchSession();
        session.professional.selectInspector('混音');
        addTearDown(session.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            pairingIsWeb: true,
            session: session,
            audioDiagnostics: bridge.bundleListenable.value,
            audioDiagnosticsListenable: bridge.bundleListenable,
            onResetAudioLiveCapture: bridge.resetLiveCapture,
          ),
        );
        await tester.pumpAndSettle();

        await _scrollToAudioDiagnosticsDock(tester, session);
        final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        // Starts in honest empty state.
        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        // Live-publish real pure-Dart V-024 diagnostics.
        final parity = dsp.V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 0.25,
        );
        final qualRecords =
            AudioDiagnosticsHostAdapter.buildV024QualificationRecords(
          v024DurationSeconds: 0.25,
        );
        expect(
          bridge.publishV024Diagnostics(
            parityReport: parity,
            qualificationRecords: qualRecords,
          ),
          isTrue,
        );
        await tester.pumpAndSettle();

        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsNothing);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsOneWidget);
        expect(
          find.byType(AudioV024QualificationBundleStrip),
          findsOneWidget,
        );

        // Verify A11 JSON summary copy integration.
        final copyBtn = find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey);
        expect(copyBtn, findsOneWidget);
        final copySize = tester.getSize(copyBtn);
        expect(copySize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(copySize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.ensureVisible(copyBtn);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedClipboardText, isNotNull);
        expect(
          copiedClipboardText,
          contains('"schema": "studio.audio.diagnostics.evidence.v1"'),
        );
        expect(copiedClipboardText, contains('"activeStripCount": 2'));

        // Verify >=48x48dp one-tap reset returns to honest empty state.
        final resetBtn = find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey);
        expect(resetBtn, findsOneWidget);
        final resetSize = tester.getSize(resetBtn);
        expect(resetSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(resetSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    test(
      'T3: Empty V-024 payload and post-dispose calls fail closed without corrupting state',
      () {
        final bridge = WebAudioDiagnosticsLiveBridge();

        // Empty payload fails closed.
        expect(bridge.publishV024Diagnostics(), isFalse);
        expect(bridge.lastErrorCode, 'EMPTY_V024_DIAGNOSTICS');
        expect(bridge.acceptedV024Updates, 0);
        expect(bridge.bundleListenable.value, isNull);

        expect(
          bridge.publishV024Diagnostics(
            qualificationRecords: const <dsp.V024SliceEvidenceRecord>[],
          ),
          isFalse,
        );
        expect(bridge.lastErrorCode, 'EMPTY_V024_DIAGNOSTICS');

        // Valid update preserved if followed by an empty update.
        final parity = dsp.V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 0.25,
        );
        expect(bridge.publishV024Diagnostics(parityReport: parity), isTrue);
        final before = bridge.bundleListenable.value;
        expect(before, isNotNull);

        expect(bridge.publishV024Diagnostics(), isFalse);
        expect(bridge.lastErrorCode, 'EMPTY_V024_DIAGNOSTICS');
        expect(bridge.bundleListenable.value, same(before));

        // Post-dispose operations fail closed safely.
        bridge.dispose();
        expect(
          bridge.publishV024Diagnostics(parityReport: parity),
          isFalse,
        );
        expect(bridge.lastErrorCode, 'BRIDGE_DISPOSED');
        expect(
          bridge.ingestPulseStatusJson(const <String, Object?>{}),
          isFalse,
        );
        expect(bridge.lastErrorCode, 'BRIDGE_DISPOSED');
        expect(() => bridge.resetLiveCapture(), returnsNormally);
      },
    );

    testWidgets(
      'T4: Three viewports (1280x800, 390x844, 844x390) render Web live AudioDiagnosticsDock and JSON preview with zero overflow',
      (tester) async {
        final parity = dsp.V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 0.25,
        );
        final qualRecords =
            AudioDiagnosticsHostAdapter.buildV024QualificationRecords(
          v024DurationSeconds: 0.25,
        );

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await _setViewport(tester, size);
          final bridge = WebAudioDiagnosticsLiveBridge();
          bridge.publishV024Diagnostics(
            parityReport: parity,
            qualificationRecords: qualRecords,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioDiagnosticsDock(
                    key: ValueKey<Size>(size),
                    data: bridge.bundleListenable.value,
                    dataListenable: bridge.bundleListenable,
                    onResetLiveCapture: bridge.resetLiveCapture,
                    initiallyExpanded: true,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final toggleJson = find.byKey(
            AudioDiagnosticsDock.toggleEvidenceJsonKey,
          );
          await tester.ensureVisible(toggleJson);
          await tester.tap(toggleJson);
          await tester.pumpAndSettle();

          expect(
            find.byKey(AudioDiagnosticsDock.evidenceJsonPreviewKey),
            findsOneWidget,
            reason: 'JSON preview should render at $size',
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Zero RenderFlex overflow expected at $size',
          );
          bridge.dispose();
        }
      },
    );

    test(
      'T5: apps/studio_web/lib/main.dart wiring and static Web-safe/redline guard',
      () {
        final mainSource = File('lib/main.dart').readAsStringSync();
        expect(mainSource, contains("import 'web_audio_diagnostics_live_bridge.dart';"));
        expect(mainSource, contains('WebAudioDiagnosticsLiveBridge()'));
        expect(
          mainSource,
          contains('audioDiagnosticsListenable: audioLiveBridge.bundleListenable'),
        );
        expect(
          mainSource,
          contains('onResetAudioLiveCapture: audioLiveBridge.resetLiveCapture'),
        );

        final bridgeSource =
            File('lib/web_audio_diagnostics_live_bridge.dart').readAsStringSync();
        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:web/web.dart',
          'package:flutter/material.dart',
          'package:studio_editor_ui/studio_editor_ui.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'Timer.',
          'DateTime.now',
          'syncLock',
          'SetAudioTrackState',
          'LimiterExportAdmission',
        ]) {
          expect(
            bridgeSource,
            isNot(contains(forbidden)),
            reason: 'Forbidden token found in bridge: $forbidden',
          );
        }
      },
    );
  });
}
