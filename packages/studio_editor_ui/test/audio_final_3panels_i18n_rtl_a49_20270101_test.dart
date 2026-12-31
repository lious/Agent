import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

const _trackA1 = 'track-a41-1';
const _clip1Id = 'clip-a41-1';

DesktopWorkbenchSession _createAudioSession() {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((tr) => tr['kind'] == 'video');
  final baseClip = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a41';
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
  c['name'] = 'A49 Voiceover';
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
    'name': '音频轨 1',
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
    clips: const <WorkbenchClip>[
      WorkbenchClip(
        id: _clip1Id,
        label: 'A49 Voiceover',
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


Widget _buildAll3(DesktopWorkbenchSession session) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AudioEnvelopeLoudnessStrip(controller: session.professional),
      const SizedBox(height: 12),
      const AudioI023UnderrunPhaseStrip(samples: []),
      const SizedBox(height: 12),
      const AudioV024ParityDiagnosticsStrip(),
    ],
  );
}

Widget _wrapWithLocale(
  DesktopWorkbenchSession session, {
  WorkbenchLocaleStore? store,
  ThemeData? theme,
}) {
  final content = _buildAll3(session);
  if (store == null) {
    return MaterialApp(
      theme: theme ?? EditingBayTokens.themeData(),
      home: Scaffold(body: SingleChildScrollView(child: content)),
    );
  }
  return AnimatedBuilder(
    animation: store,
    builder: (context, _) => WorkbenchLocaleScope(
      store: store,
      child: MaterialApp(
        theme: theme ?? EditingBayTokens.themeData(),
        home: Directionality(
          textDirection: store.chromeDirection,
          child: Scaffold(body: SingleChildScrollView(child: content)),
        ),
      ),
    ),
  );
}

List<String> _allVisibleTexts(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .where((s) => s.isNotEmpty)
      .toList();
}

void main() {
  testWidgets(
    'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(_wrapWithLocale(session));
      await tester.pumpAndSettle();

      expect(find.byKey(AudioEnvelopeLoudnessStrip.copySummaryKey), findsOneWidget);
      expect(find.byKey(AudioI023UnderrunPhaseStrip.honestyBannerKey), findsOneWidget);
      expect(find.byKey(AudioV024ParityDiagnosticsStrip.honestyBannerKey), findsOneWidget);
      expect(
        _allVisibleTexts(tester).any((s) => RegExp(r'[\u4e00-\u9fff]').hasMatch(s)),
        isTrue,
      );
    },
  );

  testWidgets(
    'T2: 5-locale hot switch updates all 3 panels & interactive feedback with zero CJK in en/es/ar',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
      addTearDown(localeStore.dispose);

      await tester.pumpWidget(_wrapWithLocale(session, store: localeStore));
      await tester.pumpAndSettle();

      // Trigger feedback ONCE in zh-CN, then hot-switch all 5 locales WITHOUT re-tapping
      final zeroBtn = find.byKey(AudioEnvelopeLoudnessStrip.masterGainResetKey);
      await tester.ensureVisible(zeroBtn);
      await tester.pumpAndSettle();
      await tester.tap(zeroBtn);
      await tester.pumpAndSettle();
      expect(
        _allVisibleTexts(tester).any((s) => s.contains('主总线增益已归零 0.0 dB')),
        isTrue,
      );

      for (final loc in StudioUiLocale.values) {
        localeStore.selectLocale(loc);
        await tester.pumpAndSettle();

        final texts = _allVisibleTexts(tester);
        if (loc == StudioUiLocale.en ||
            loc == StudioUiLocale.es ||
            loc == StudioUiLocale.ar) {
          final cjkLeaks =
              texts.where((s) => RegExp(r'[\u4e00-\u9fff]').hasMatch(s)).toList();
          expect(
            cjkLeaks,
            isEmpty,
            reason: 'Locale $loc leaked CJK strings: $cjkLeaks',
          );
        }
        if (loc == StudioUiLocale.en) {
          expect(
            texts.any((s) => s.contains('Master bus gain reset to 0.0 dB')),
            isTrue,
            reason: 'Expected English master bus feedback in $texts',
          );
        }
      }
    },
  );

  testWidgets(
    'T3: Arabic RTL flips outer directionality while 3 permanent pure-technical LTR guards isolate exact tokens',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(localeStore.dispose);

      await tester.pumpWidget(_wrapWithLocale(session, store: localeStore));
      await tester.pumpAndSettle();

      final envDir = tester.widget<Directionality>(
        find.byKey(const Key('a49_envelope_loudness_technical_ltr')),
      );
      final i023Dir = tester.widget<Directionality>(
        find.byKey(const Key('a49_i023_phase_technical_ltr')),
      );
      final v024Dir = tester.widget<Directionality>(
        find.byKey(const Key('a49_v024_parity_technical_ltr')),
      );

      expect(envDir.textDirection, TextDirection.ltr);
      expect(i023Dir.textDirection, TextDirection.ltr);
      expect(v024Dir.textDirection, TextDirection.ltr);

      final envText = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('a49_envelope_loudness_technical_ltr')),
              matching: find.byType(Text),
            ),
          )
          .data;
      final i023Text = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('a49_i023_phase_technical_ltr')),
              matching: find.byType(Text),
            ),
          )
          .data;
      final v024Text = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('a49_v024_parity_technical_ltr')),
              matching: find.byType(Text),
            ),
          )
          .data;

      expect(envText, '[-96, 12] dB · LUFS / dBTP');
      expect(i023Text, 'pa_mainloop_prepare/poll/dispatch');
      expect(v024Text, 'V-024 · defaultExportUsesLimiter=false');
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(localeStore.dispose);

      for (final skin in [
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ]) {
        for (final size in const [
          Size(390, 844),
          Size(820, 1180),
          Size(1440, 900),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            _wrapWithLocale(
              session,
              store: localeStore,
              theme: EditingBayTokens.themeDataFor(skinMode: skin, accentPreset: EditingBayAccentPreset.iceBlue),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'T5: English honesty locks preserve [-96, 12] dB, official Pulse path & default-off limiter without CJK',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
      addTearDown(localeStore.dispose);

      await tester.pumpWidget(_wrapWithLocale(session, store: localeStore));
      await tester.pumpAndSettle();

      final texts = _allVisibleTexts(tester);
      expect(texts.any((s) => s.contains('[-96, 12] dB')), isTrue);
      expect(texts.any((s) => s.contains('pa_mainloop_prepare/poll/dispatch')), isTrue);
      expect(texts.any((s) => s.contains('defaultExportUsesLimiter=false')), isTrue);
      expect(
        texts.where((s) => RegExp(r'[\u4e00-\u9fff]').hasMatch(s)),
        isEmpty,
      );
    },
  );

  test(
    'T6: static Web-safe, commercial redline & zero non-comment CJK guard across final 3 audio panels',
    () {
      const targetFiles = [
        'lib/audio_envelope_loudness_strip.dart',
        'lib/audio_i023_underrun_phase_strip.dart',
        'lib/audio_v024_parity_diagnostics_strip.dart',
      ];
      const forbidden = [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'runtimeType.toString',
        '剪映式',
      ];

      for (final rel in targetFiles) {
        final src = File(rel).readAsStringSync();
        for (final token in forbidden) {
          expect(
            src.contains(token),
            isFalse,
            reason: '$rel must not contain forbidden token $token',
          );
        }
        final cjkLines = src
            .split('\n')
            .where(
              (l) =>
                  !l.trimLeft().startsWith('//') &&
                  RegExp(r'[\u4e00-\u9fff]').hasMatch(l),
            )
            .toList();
        expect(
          cjkLines,
          isEmpty,
          reason: '$rel still has ${cjkLines.length} non-comment CJK lines',
        );
      }
    },
  );
}
