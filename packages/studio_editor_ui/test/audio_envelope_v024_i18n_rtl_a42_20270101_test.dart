import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

const _trackA1 = 'track-a42-1';
const _clip1Id = 'clip-a42-1';

DesktopWorkbenchSession _createAudioSession({
  String trackName = 'Audio 1',
  String clipName = 'Main VO',
}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((tr) => tr['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a42';
  ((raw['assets'] as List).first['streams'] as List).add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '10'},
    'height': null,
    'id': audioStreamId,
    'nominalFrameRate': null,
    'pixelFormat': null,
    'profile': null,
    'rotationDeg': 0,
    'sampleRate': 48000,
    'startPTS': '0',
    'timeBase': {'d': 48000, 'n': '1'},
    'type': 'audio',
    'variableFrameRate': false,
    'width': null,
  });

  final c = jsonDecode(jsonEncode(baseClip)) as Map<String, dynamic>;
  c['id'] = _clip1Id;
  c['trackId'] = _trackA1;
  c['name'] = clipName;
  c['effectIds'] = <String>[];
  (c['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
  c['sourceRange'] = {
    'start': {'n': '0', 'd': 1},
    'duration': {'n': '4', 'd': 1},
  };
  c['timelineRange'] = {
    'start': {'n': '0', 'd': 1},
    'duration': {'n': '4', 'd': 1},
  };

  tracks.add({
    'id': _trackA1,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': trackName,
    'order': 2,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [c],
  });
  seq['duration'] = {'n': '4', 'd': 1};

  final session = DesktopWorkbenchSession();
  session.commitProfessional(
    const {},
    clips: <WorkbenchClip>[
      WorkbenchClip(
        id: _clip1Id,
        label: clipName,
        trackId: _trackA1,
        startUs: 0,
        durationUs: 4000000,
      ),
    ],
  );
  session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));
  session.selectClip(_clip1Id);
  return session;
}

Widget _wrapWithLocale(
  WorkbenchLocaleStore store,
  Widget child, {
  ThemeData? theme,
}) {
  return AnimatedBuilder(
    animation: store,
    builder: (context, _) => WorkbenchLocaleScope(
      store: store,
      child: MaterialApp(
        theme: theme ?? EditingBayTokens.themeData(),
        home: Directionality(
          textDirection: store.chromeDirection,
          child: Scaffold(
            body: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  );
}

dsp.V024AutomationManualGainParityReport _sampleReport() {
  return dsp.V024AutomationManualGainParityHarness.run(
    sampleRate: 48000,
    durationSeconds: 0.25,
  );
}

void main() {
  group('Slice A42: AudioEnvelope & V024 5-Locale RTL i18n', () {
    testWidgets(
      'T1: default no-scope and zh-CN preserve existing Chinese copy, keys and permanentHonestyLocks',
      (tester) async {
        final session = _createAudioSession();
        addTearDown(session.dispose);
        final report = _sampleReport();

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    AudioEnvelopeLoudnessStrip(
                      controller: session.professional,
                    ),
                    AudioV024ParityDiagnosticsStrip(initialReport: report),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('音频淡入淡出包络 · 主总线混音 · 只读响度诊断（Slice A6/A15）'),
          findsOneWidget,
        );
        expect(find.text('淡入 0.5s'), findsOneWidget);
        expect(find.text('双端对称淡入淡出'), findsOneWidget);
        expect(find.text('复制音频摘要'), findsOneWidget);
        expect(find.text('音频 V-024 自动化与手动增益一致度只读诊断'), findsOneWidget);
        expect(find.text('运行本地纯 Dart 诊断'), findsOneWidget);
        expect(find.text('复制只读摘要'), findsOneWidget);
        expect(find.text('I-023 仍开放'), findsOneWidget);
        expect(
          AudioEnvelopeLoudnessStrip.permanentHonestyLocks,
          contains('defaultExportUsesLimiter == false'),
        );
        expect(
          AudioV024ParityDiagnosticsStrip.permanentHonestyLocks,
          contains('defaultExportUsesLimiter=false'),
        );
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates both panels without losing custom fade, report or undo/redo',
      (tester) async {
        final session = _createAudioSession();
        addTearDown(session.dispose);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(store.dispose);
        final report = _sampleReport();

        await tester.pumpWidget(
          _wrapWithLocale(
            store,
            Column(
              children: [
                AudioEnvelopeLoudnessStrip(controller: session.professional),
                AudioV024ParityDiagnosticsStrip(initialReport: report),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(AudioEnvelopeLoudnessStrip.customFadePlusKey));
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.customFadePlusKey),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(AudioEnvelopeLoudnessStrip.masterGainPlusKey));
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.masterGainPlusKey),
        );
        await tester.pumpAndSettle();
        expect(session.canUndo, isTrue);

        store.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Audio Fade Envelope · Master Bus Mixer · Read-Only Loudness (Slice A6/A15)',
          ),
          findsOneWidget,
        );
        expect(find.text('Run Local Pure-Dart Diagnostics'), findsOneWidget);
        expect(find.textContaining('0.6s'), findsOneWidget);

        store.selectLocale(StudioUiLocale.ja);
        await tester.pumpAndSettle();
        expect(find.text('ローカル Pure-Dart 診断を実行'), findsOneWidget);

        store.selectLocale(StudioUiLocale.es);
        await tester.pumpAndSettle();
        expect(
          find.text('Ejecutar diagnóstico local en Dart puro'),
          findsOneWidget,
        );

        store.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        expect(find.text('تشغيل التشخيص المحلي بـ Dart الخالص'), findsOneWidget);
        expect(find.textContaining('0.6s'), findsOneWidget);
        expect(session.canUndo, isTrue);
      },
    );

    testWidgets(
      'T3: English display layer leaves zero residual Chinese across titles, chips, badges, empty state and feedback',
      (tester) async {
        final session = _createAudioSession(
          trackName: 'Audio 1',
          clipName: 'Main VO',
        );
        addTearDown(session.dispose);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(store.dispose);
        final report = _sampleReport();

        await tester.pumpWidget(
          _wrapWithLocale(
            store,
            Column(
              children: [
                AudioEnvelopeLoudnessStrip(controller: session.professional),
                AudioV024ParityDiagnosticsStrip(initialReport: report),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(AudioEnvelopeLoudnessStrip.masterGainResetKey));
        await tester.tap(
          find.byKey(AudioEnvelopeLoudnessStrip.masterGainResetKey),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(AudioV024ParityDiagnosticsStrip.filterFailedKey));
        await tester.tap(
          find.byKey(AudioV024ParityDiagnosticsStrip.filterFailedKey),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(AudioV024ParityDiagnosticsStrip.copySummaryButtonKey));
        await tester.tap(
          find.byKey(AudioV024ParityDiagnosticsStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        final hanRegex = RegExp(r'[\u4E00-\u9FFF]');
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data ?? '')
            .where((t) => t.isNotEmpty)
            .toList();
        expect(texts, isNotEmpty);
        for (final t in texts) {
          expect(
            hanRegex.hasMatch(t),
            isFalse,
            reason: 'Unexpected residual Chinese in English UI: "$t"',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL flips outer directionality while forcing technical metrics LTR guards',
      (tester) async {
        final session = _createAudioSession();
        addTearDown(session.dispose);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(store.dispose);
        final report = _sampleReport();

        await tester.pumpWidget(
          _wrapWithLocale(
            store,
            Column(
              children: [
                AudioEnvelopeLoudnessStrip(controller: session.professional),
                AudioV024ParityDiagnosticsStrip(initialReport: report),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(
            tester.element(find.byType(AudioEnvelopeLoudnessStrip)),
          ),
          TextDirection.rtl,
        );
        expect(
          Directionality.of(
            tester.element(find.byType(AudioV024ParityDiagnosticsStrip)),
          ),
          TextDirection.rtl,
        );

        final envLtr = tester.widget<Directionality>(
          find.byKey(const Key('a42-envelope-technical-ltr')),
        );
        expect(envLtr.textDirection, TextDirection.ltr);

        final v024Ltr = tester.widget<Directionality>(
          find.byKey(const Key('a42-v024-technical-ltr')),
        );
        expect(v024Ltr.textDirection, TextDirection.ltr);
      },
    );

    testWidgets(
      'T5: Arabic RTL x lightStudio & highContrastLight across 3 viewports zero overflow and >=48x48dp touch targets',
      (tester) async {
        final viewports = <Size>[
          const Size(1440, 900),
          const Size(1024, 768),
          const Size(390, 844),
        ];
        final modes = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];
        final report = _sampleReport();

        for (final mode in modes) {
          for (final vp in viewports) {
            final session = _createAudioSession();
            addTearDown(session.dispose);
            final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            addTearDown(store.dispose);

            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            await tester.pumpWidget(
              _wrapWithLocale(
                store,
                Column(
                  children: [
                    AudioEnvelopeLoudnessStrip(
                      controller: session.professional,
                    ),
                    AudioV024ParityDiagnosticsStrip(initialReport: report),
                  ],
                ),
                theme: EditingBayTokens.themeDataFor(
                  skinMode: mode,
                  accentPreset: EditingBayAccentPreset.emerald,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            final runSize = tester.getSize(
              find.byKey(AudioV024ParityDiagnosticsStrip.runButtonKey),
            );
            expect(runSize.width, greaterThanOrEqualTo(48.0));
            expect(runSize.height, greaterThanOrEqualTo(48.0));

            final symSize = tester.getSize(
              find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
            );
            expect(symSize.width, greaterThanOrEqualTo(48.0));
            expect(symSize.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test(
      'T6: Web-safe redlines and zero residual static EditingBayTokens colors across all 4 core audio UI panels',
      () {
        final files = <String>[
          'lib/audio_envelope_v024_i18n.dart',
          'lib/audio_envelope_loudness_strip.dart',
          'lib/audio_v024_parity_diagnostics_strip.dart',
          'lib/audio_mixer_keyframes_strip.dart',
          'lib/inspector_audio_gain_keyframe_controls.dart',
        ];
        final forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'DateTime.now',
          'Timer.',
          '剪映式',
        ];
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo)\b',
        );

        for (final path in files) {
          final file = File(path);
          expect(file.existsSync(), isTrue, reason: 'Missing file: $path');
          final src = file.readAsStringSync();
          for (final token in forbidden) {
            expect(
              src.contains(token),
              isFalse,
              reason: '$path must not contain forbidden token "$token"',
            );
          }
          expect(
            staticColorPattern.hasMatch(src),
            isFalse,
            reason: '$path still has static EditingBayTokens color reference',
          );
        }
      },
    );
  });
}
