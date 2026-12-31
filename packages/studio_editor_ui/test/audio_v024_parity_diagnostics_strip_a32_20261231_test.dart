import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

dsp.V024AutomationManualGainParityReport _mixedReport() {
  return const dsp.V024AutomationManualGainParityReport(
    sampleRate: 48000,
    durationSeconds: 1.5,
    allPassed: false,
    i009ManualGainPreserved: true,
    scenarios: [
      dsp.V024AutomationParityScenarioResult(
        scenarioId: 'ramp_pass',
        ceilingDb: -1.0,
        measuredTruePeakDbtp: -1.12,
        preview512VsExportMaxDiff: 1e-6,
        preview1024VsExportMaxDiff: 1e-6,
        defaultExportBypassMaxDiff: 0.0,
        lengthDeltaSamples: 0,
        hasNonFinite: false,
        rawMixSha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        exportSha256: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        preview512Sha256: 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
        preview1024Sha256: 'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd',
        defaultExportSha256: 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee',
        manualGainPreserved: true,
        passed: true,
      ),
      dsp.V024AutomationParityScenarioResult(
        scenarioId: 'spike_fail',
        ceilingDb: -1.0,
        measuredTruePeakDbtp: -0.45,
        preview512VsExportMaxDiff: 2e-3,
        preview1024VsExportMaxDiff: 2e-3,
        defaultExportBypassMaxDiff: 0.0,
        lengthDeltaSamples: 0,
        hasNonFinite: false,
        rawMixSha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        exportSha256: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        preview512Sha256: 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
        preview1024Sha256: 'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd',
        defaultExportSha256: 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee',
        manualGainPreserved: true,
        passed: false,
      ),
    ],
  );
}

dsp.V024AutomationManualGainParityReport _allPassReport() {
  return const dsp.V024AutomationManualGainParityReport(
    sampleRate: 48000,
    durationSeconds: 1.5,
    allPassed: true,
    i009ManualGainPreserved: true,
    scenarios: [
      dsp.V024AutomationParityScenarioResult(
        scenarioId: 'ramp_pass',
        ceilingDb: -1.0,
        measuredTruePeakDbtp: -1.12,
        preview512VsExportMaxDiff: 1e-6,
        preview1024VsExportMaxDiff: 1e-6,
        defaultExportBypassMaxDiff: 0.0,
        lengthDeltaSamples: 0,
        hasNonFinite: false,
        rawMixSha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        exportSha256: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        preview512Sha256: 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
        preview1024Sha256: 'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd',
        defaultExportSha256: 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee',
        manualGainPreserved: true,
        passed: true,
      ),
    ],
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

bool _hasLiveRegion(WidgetTester tester, Finder target) {
  final ancestors = find.ancestor(of: target, matching: find.byType(Semantics));
  for (final element in ancestors.evaluate()) {
    final widget = element.widget as Semantics;
    if (widget.properties.liveRegion == true) {
      return true;
    }
  }
  final self = target.evaluate().first.widget;
  if (self is Semantics && self.properties.liveRegion == true) {
    return true;
  }
  return false;
}

void main() {
  group('Slice A32: AudioV024ParityDiagnosticsStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & 5 liveRegions',
      (tester) async {
        expect(
          AudioV024ParityDiagnosticsStrip.stripKey,
          const Key('audio-v024-parity-diagnostics-strip'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.honestyBannerKey,
          const Key('v024-parity-honesty-banner'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.runButtonKey,
          const Key('v024-parity-run-button'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.copySummaryButtonKey,
          const Key('a22-v024-parity-copy-summary'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.copiedBadgeKey,
          const Key('a22-v024-parity-copied-badge'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.statusBadgeKey,
          const Key('a22-v024-parity-status-badge'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.errorBannerKey,
          const Key('a22-v024-parity-error-banner'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.filterAllKey,
          const Key('a22-v024-parity-filter-all'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.filterFailedKey,
          const Key('a22-v024-parity-filter-failed'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.filterPassedKey,
          const Key('a22-v024-parity-filter-passed'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.filterEmptyKey,
          const Key('a22-v024-parity-filter-empty'),
        );

        await tester.pumpWidget(
          _wrap(
            AudioV024ParityDiagnosticsStrip(initialReport: _allPassReport()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.ancestor(
            of: find.byKey(AudioV024ParityDiagnosticsStrip.stripKey),
            matching: find.byWidgetPredicate(
              (w) => w is Material && w.clipBehavior == Clip.antiAlias,
            ),
          ),
          findsWidgets,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024ParityDiagnosticsStrip.honestyBannerKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024ParityDiagnosticsStrip.statusBadgeKey),
          ),
          isTrue,
        );

        // Filter failed on all-pass report -> empty state has liveRegion
        await tester.tap(
          find.byKey(AudioV024ParityDiagnosticsStrip.filterFailedKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioV024ParityDiagnosticsStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024ParityDiagnosticsStrip.filterEmptyKey),
          ),
          isTrue,
        );

        // Throwing runDiagnostics -> error banner has liveRegion
        await tester.pumpWidget(
          _wrap(
            AudioV024ParityDiagnosticsStrip(
              runDiagnostics: () => throw StateError('simulated parity error'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(AudioV024ParityDiagnosticsStrip.runButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioV024ParityDiagnosticsStrip.errorBannerKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024ParityDiagnosticsStrip.errorBannerKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: run/copy buttons & 3 filter chips expose MergeSemantics + button/enabled/selected',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(
              AudioV024ParityDiagnosticsStrip(initialReport: _mixedReport()),
            ),
          );
          await tester.pumpAndSettle();

          for (final key in [
            AudioV024ParityDiagnosticsStrip.runButtonKey,
            AudioV024ParityDiagnosticsStrip.copySummaryButtonKey,
            AudioV024ParityDiagnosticsStrip.filterAllKey,
            AudioV024ParityDiagnosticsStrip.filterFailedKey,
            AudioV024ParityDiagnosticsStrip.filterPassedKey,
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsWidgets,
            );
            final node = tester.getSemantics(finder);
            expect(node.flagsCollection.isButton, isTrue);
            expect(node.flagsCollection.isEnabled, Tristate.isTrue);
          }

          expect(
            tester
                .getSemantics(
                  find.byKey(AudioV024ParityDiagnosticsStrip.filterAllKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioV024ParityDiagnosticsStrip.filterFailedKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await tester.tap(
            find.byKey(AudioV024ParityDiagnosticsStrip.filterFailedKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioV024ParityDiagnosticsStrip.filterFailedKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock summary, 5 permanentHonestyLocks, Clipboard + onSummaryCopied & timer-free reset',
      (tester) async {
        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedClipboard = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        var callbackCount = 0;
        await tester.pumpWidget(
          _wrap(
            AudioV024ParityDiagnosticsStrip(
              initialReport: _mixedReport(),
              onSummaryCopied: () => callbackCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(AudioV024ParityDiagnosticsStrip.permanentHonestyLocks.length, 5);
        await tester.tap(
          find.byKey(AudioV024ParityDiagnosticsStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(callbackCount, 1);
        expect(copiedClipboard, isNotNull);
        for (final lock in AudioV024ParityDiagnosticsStrip.permanentHonestyLocks) {
          expect(copiedClipboard, contains(lock));
        }
        expect(
          find.byKey(AudioV024ParityDiagnosticsStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024ParityDiagnosticsStrip.copiedBadgeKey),
          ),
          isTrue,
        );

        await tester.tap(
          find.byKey(AudioV024ParityDiagnosticsStrip.filterPassedKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioV024ParityDiagnosticsStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrap(
              AudioV024ParityDiagnosticsStrip(initialReport: _mixedReport()),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            AudioV024ParityDiagnosticsStrip.runButtonKey,
            AudioV024ParityDiagnosticsStrip.copySummaryButtonKey,
            AudioV024ParityDiagnosticsStrip.filterAllKey,
            AudioV024ParityDiagnosticsStrip.filterFailedKey,
            AudioV024ParityDiagnosticsStrip.filterPassedKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test('T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 5 honesty locks guard', () {
      final src = File('lib/audio_v024_parity_diagnostics_strip.dart')
          .readAsStringSync();
      for (final forbidden in [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(src, isNot(contains(forbidden)));
      }
      expect(src, contains('Clip.antiAlias'));
      expect(src, contains('MergeSemantics'));
      expect(src, contains('liveRegion: true'));
      expect(src, contains('permanentHonestyLocks'));
      expect(src, contains('v024-parity-scenario-list'));
      expect(src, contains('defaultExportUsesLimiter=false'));
      expect(src, contains('i023Closed=false'));
    });
  });
}
