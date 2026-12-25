import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

AudioDiagnosticsBundleData _buildSampleBundle() {
  final collector = I023PulseLiveTelemetryCollector();
  collector.ingestPulseStatusJson(
    const <String, Object?>{
      'clockSource': 'pulse-service-noninterpolated',
      'pumpPolicy': 'pulse-event-poll-max2000us',
      'presentedSample': 960,
      'underruns': 0,
    },
    phase: I023PulseLifecyclePhase.startup,
    timestampMs: 0,
  );
  collector.ingestPulseStatusJson(
    const <String, Object?>{
      'clockSource': 'pulse-service-noninterpolated',
      'pumpPolicy': 'pulse-event-poll-max2000us',
      'presentedSample': 1920,
      'underruns': 1,
    },
    phase: I023PulseLifecyclePhase.resume,
    timestampMs: 40,
  );
  collector.finalizeCurrentRun(runId: 'a11-run-1');
  final runs = collector.completedRuns;
  final allSamples = <I023PulsePhaseSample>[
    for (final run in runs) ...run.samples,
  ];
  final soakReport = I023PulseMultiRunSoakEvaluator.evaluate(runs);
  return AudioDiagnosticsBundleData(
    underrunSamples: allSamples,
    soakRuns: runs,
    closureSoakReport: soakReport,
  );
}

void main() {
  group('Slice A11: AudioDiagnosticsDock deterministic JSON evidence summary', () {
    test('T1: deterministic JSON & all 12 permanent I-023/V-024 honesty locks', () {
      final emptyJson1 = AudioDiagnosticsDock.buildDeterministicEvidenceJson(null);
      final emptyJson2 = AudioDiagnosticsDock.buildDeterministicEvidenceJson(
        const AudioDiagnosticsBundleData(),
      );
      expect(emptyJson1, equals(emptyJson2));

      final emptyDecoded = jsonDecode(emptyJson1) as Map<String, Object?>;
      expect(emptyDecoded['schema'], equals('studio.audio.diagnostics.evidence.v1'));
      expect(emptyDecoded['supportedStripCount'], equals(6));
      expect(emptyDecoded['activeStripCount'], equals(0));
      expect(emptyDecoded['hasAnyCapture'], isFalse);

      final emptyCounts = emptyDecoded['counts']! as Map<String, Object?>;
      expect(emptyCounts['underrunSampleCount'], equals(0));
      expect(emptyCounts['soakRunCount'], equals(0));
      expect(emptyCounts['hasTrendComparison'], isFalse);
      expect(emptyCounts['hasClosureSoakReport'], isFalse);
      expect(emptyCounts['hasClosureTrendReport'], isFalse);
      expect(emptyCounts['hasV024ParityReport'], isFalse);
      expect(emptyCounts['v024QualificationRecordCount'], equals(0));

      final bundle = _buildSampleBundle();
      final jsonA = bundle.toDeterministicEvidenceJson();
      final jsonB = AudioDiagnosticsDock.buildDeterministicEvidenceJson(bundle);
      expect(jsonA, equals(jsonB));

      final decoded = jsonDecode(jsonA) as Map<String, Object?>;
      expect(decoded['schema'], equals('studio.audio.diagnostics.evidence.v1'));
      expect(decoded['supportedStripCount'], equals(6));
      expect(decoded['activeStripCount'], equals(3));
      expect(decoded['hasAnyCapture'], isTrue);

      final counts = decoded['counts']! as Map<String, Object?>;
      expect(counts['underrunSampleCount'], equals(2));
      expect(counts['soakRunCount'], equals(1));
      expect(counts['hasClosureSoakReport'], isTrue);

      final i023Locks = decoded['i023HonestyLocks']! as Map<String, Object?>;
      expect(i023Locks['clockSource'], equals('pulse-service-noninterpolated'));
      expect(i023Locks['pumpPolicy'], equals('pulse-event-poll-max2000us'));
      expect(i023Locks['physicalPresentationVerified'], isFalse);
      expect(i023Locks['i023Closed'], isFalse);
      expect(i023Locks['canCloseI023'], isFalse);
      expect(i023Locks['verifiedOnLinuxNullSinkOnly'], isTrue);
      expect(i023Locks['singleRunPassIsSufficient'], isFalse);
      expect(i023Locks['provesPhysicalHardwareFix'], isFalse);

      final v024Locks = decoded['v024HonestyLocks']! as Map<String, Object?>;
      expect(v024Locks['defaultExportUsesLimiter'], isFalse);
      expect(v024Locks['v024OfficialGateFlipped'], isFalse);
      expect(v024Locks['verifiedOnLinuxCpuOnly'], isTrue);
      expect(v024Locks['platformReviewAccepted'], isFalse);
    });

    testWidgets(
      'T2: inline JSON toggle & one-tap clipboard copy with zero dialogs',
      (tester) async {
        String? clipboardText;
        String? callbackText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            clipboardText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final bundle = _buildSampleBundle();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioDiagnosticsDock(
                  data: bundle,
                  initiallyExpanded: true,
                  onEvidenceJsonCopied: (json) => callbackText = json,
                ),
              ),
            ),
          ),
        );

        // JSON preview is collapsed by default (progressive disclosure).
        expect(find.byKey(AudioDiagnosticsDock.toggleEvidenceJsonKey), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.evidenceJsonPreviewKey), findsNothing);
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsNothing);

        // Expand inline JSON preview.
        await tester.tap(find.byKey(AudioDiagnosticsDock.toggleEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.evidenceJsonPreviewKey), findsOneWidget);
        expect(find.textContaining('studio.audio.diagnostics.evidence.v1'), findsOneWidget);
        expect(find.textContaining('"i023Closed": false'), findsOneWidget);
        expect(find.textContaining('"defaultExportUsesLimiter": false'), findsOneWidget);

        // Copy JSON summary inline.
        await tester.tap(find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey));
        await tester.pumpAndSettle();
        final expectedJson = bundle.toDeterministicEvidenceJson();
        expect(clipboardText, equals(expectedJson));
        expect(callbackText, equals(expectedJson));
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsOneWidget);

        // Zero dialogs or modal bottom sheets.
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
      },
    );

    testWidgets(
      'T3: live ValueNotifier updates and reset immediately refresh JSON preview',
      (tester) async {
        final notifier = ValueNotifier<AudioDiagnosticsBundleData?>(null);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioDiagnosticsDock(
                  dataListenable: notifier,
                  initiallyExpanded: true,
                  onResetLiveCapture: () => notifier.value = null,
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(AudioDiagnosticsDock.toggleEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(find.textContaining('"hasAnyCapture": false'), findsOneWidget);

        notifier.value = _buildSampleBundle();
        await tester.pumpAndSettle();
        expect(find.textContaining('"hasAnyCapture": true'), findsOneWidget);
        expect(find.textContaining('"underrunSampleCount": 2'), findsOneWidget);

        await tester.tap(find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey));
        await tester.pumpAndSettle();
        expect(find.textContaining('"hasAnyCapture": false'), findsOneWidget);
        expect(find.textContaining('"underrunSampleCount": 0'), findsOneWidget);
      },
    );

    testWidgets(
      'T4: three viewports zero overflow and >=48x48dp touch targets',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        final bundle = _buildSampleBundle();

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioDiagnosticsDock(
                    data: bundle,
                    initiallyExpanded: true,
                    onResetLiveCapture: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(AudioDiagnosticsDock.toggleEvidenceJsonKey));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'overflow at $size');

          for (final key in <Key>[
            AudioDiagnosticsDock.toggleHeaderKey,
            AudioDiagnosticsDock.toggleEvidenceJsonKey,
            AudioDiagnosticsDock.copyEvidenceJsonKey,
            AudioDiagnosticsDock.resetLiveCaptureKey,
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width >= 48.0 && rect.height >= 48.0,
              isTrue,
              reason: '$key size $rect < 48x48 at $size',
            );
          }
        }
      },
    );

    test('T5: static Web-safe and redline guard on audio_diagnostics_dock.dart', () {
      final source = File('lib/audio_diagnostics_dock.dart').readAsStringSync();
      const forbidden = <String>[
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog(',
        'AlertDialog(',
        'showModalBottomSheet(',
        'DateTime.now',
        'Timer.',
        'syncLock',
        'SetAudioTrackState',
        'LimiterExportAdmission',
      ];
      for (final token in forbidden) {
        expect(source.contains(token), isFalse, reason: 'Forbidden token: $token');
      }
    });
  });
}
