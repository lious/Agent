import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

const _trackA1 = 'track-a48-1';
const _clip1Id = 'clip-a48-1';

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

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a48';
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
  c['name'] = 'VoiceoverClip';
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
    'name': 'AudioTrack1',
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
        label: 'VoiceoverClip',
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

Widget _buildHost({
  required DesktopWorkbenchSession session,
  WorkbenchLocaleStore? store,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
}) {
  final body = Scaffold(
    body: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AudioMixerKeyframesStrip(controller: session.professional),
            const SizedBox(height: 12),
            InspectorAudioGainKeyframeControls(controller: session.professional),
          ],
        ),
      ),
    ),
  );

  if (store == null) {
    return MaterialApp(
      themeAnimationDuration: Duration.zero,
      theme: EditingBayTokens.themeDataFor(skinMode: skinMode),
      home: body,
    );
  }

  return AnimatedBuilder(
    animation: store,
    builder: (context, _) => WorkbenchLocaleScope(
      store: store,
      child: MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: EditingBayTokens.themeDataFor(skinMode: skinMode),
        home: Directionality(
          textDirection: store.chromeDirection,
          child: body,
        ),
      ),
    ),
  );
}

List<String> _visibleTexts(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .where((s) => s.trim().isNotEmpty)
      .toList();
}

void main() {
  final cjkRe = RegExp(r'[\u4e00-\u9fff]');

  testWidgets(
    'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy and preserves public Keys',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildHost(session: session));
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(find.byType(AudioMixerKeyframesStrip), findsOneWidget);
      expect(find.byType(InspectorAudioGainKeyframeControls), findsOneWidget);
      expect(find.textContaining('多轨混音与音量关键帧'), findsOneWidget);
      expect(find.textContaining('音频片段音量关键帧'), findsOneWidget);
      expect(find.byKey(InspectorAudioGainKeyframeControls.preset0Key), findsOneWidget);
      expect(find.byKey(InspectorAudioGainKeyframeControls.presetNeg96Key), findsOneWidget);
    },
  );

  testWidgets(
    'T2: 5-locale hot switch updates both audio panels across zh-CN/en/ja/es/ar with zero CJK in en/es/ar',
    (tester) async {
      final session = _createAudioSession();
      final store = WorkbenchLocaleStore();
      addTearDown(session.dispose);
      addTearDown(store.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _buildHost(session: session, store: store),
      );
      await tester.pump();

      final snapshots = <StudioUiLocale, List<String>>{};
      for (final locale in StudioUiLocale.values) {
        store.selectLocale(locale);
        await tester.pump();
        expect(tester.takeException(), isNull);
        final texts = _visibleTexts(tester);
        snapshots[locale] = texts;
        if (locale == StudioUiLocale.en ||
            locale == StudioUiLocale.es ||
            locale == StudioUiLocale.ar) {
          final leaked = texts.where((s) => cjkRe.hasMatch(s)).toList();
          expect(
            leaked,
            isEmpty,
            reason: 'CJK leaked in $locale display layer: $leaked',
          );
        }
      }

      expect(snapshots[StudioUiLocale.en], isNot(equals(snapshots[StudioUiLocale.zhHans])));
      expect(snapshots[StudioUiLocale.ja], isNot(equals(snapshots[StudioUiLocale.en])));
      expect(snapshots[StudioUiLocale.es], isNot(equals(snapshots[StudioUiLocale.en])));
      expect(snapshots[StudioUiLocale.ar], isNot(equals(snapshots[StudioUiLocale.en])));
    },
  );

  testWidgets(
    'T3: Arabic RTL flips outer directionality while forcing both technical LTR guards',
    (tester) async {
      final session = _createAudioSession();
      final store = WorkbenchLocaleStore();
      store.selectLocale(StudioUiLocale.ar);
      addTearDown(session.dispose);
      addTearDown(store.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _buildHost(session: session, store: store),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final stripCtx = tester.element(find.byType(AudioMixerKeyframesStrip));
      expect(Directionality.of(stripCtx), TextDirection.rtl);

      final mixerLtrFinder = find.byKey(const Key('a48_mixer_keyframes_technical_ltr'));
      final gainLtrFinder = find.byKey(const Key('a48_gain_keyframe_technical_ltr'));
      expect(mixerLtrFinder, findsOneWidget);
      expect(gainLtrFinder, findsOneWidget);

      expect(
        tester.widget<Directionality>(mixerLtrFinder).textDirection,
        TextDirection.ltr,
      );
      expect(
        tester.widget<Directionality>(gainLtrFinder).textDirection,
        TextDirection.ltr,
      );
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
    (tester) async {
      final session = _createAudioSession();
      final store = WorkbenchLocaleStore();
      store.selectLocale(StudioUiLocale.ar);
      addTearDown(session.dispose);
      addTearDown(store.dispose);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const viewports = <Size>[
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ];
      const skins = <EditingBaySkinMode>[
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ];

      for (final skinMode in skins) {
        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _buildHost(
              session: session,
              store: store,
              skinMode: skinMode,
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow/exception in ar RTL $skinMode @ $size',
          );
          expect(find.byType(Dialog), findsNothing);
        }
      }
    },
  );

  testWidgets(
    'T5: English mode preserves [-96, 12] dB, SetAudioTrackState, syncLock & default-off limiter honesty copy without CJK',
    (tester) async {
      final session = _createAudioSession();
      final store = WorkbenchLocaleStore();
      store.selectLocale(StudioUiLocale.en);
      addTearDown(session.dispose);
      addTearDown(store.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _buildHost(session: session, store: store),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final joined = _visibleTexts(tester).join('\n');
      expect(joined, contains('SetAudioTrackState'));
      expect(joined, contains('syncLock'));
      expect(joined, contains('[-96, 12] dB'));
      expect(cjkRe.hasMatch(joined), isFalse);
    },
  );

  test(
    'T6: static Web-safe, commercial redline & zero non-comment CJK guard across both A48 audio panels',
    () {
      const files = <String>[
        'lib/audio_mixer_keyframes_strip.dart',
        'lib/inspector_audio_gain_keyframe_controls.dart',
      ];
      const forbidden = <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'runtimeType.toString()',
        '剪映式',
      ];
      for (final relPath in files) {
        final src = File(relPath).readAsStringSync();
        final codeLines = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .toList();
        final codeOnly = codeLines.join('\n');
        for (final token in forbidden) {
          expect(
            codeOnly.contains(token),
            isFalse,
            reason: 'Forbidden token "$token" found in $relPath',
          );
        }
        final cjkLines = codeLines.where((l) => cjkRe.hasMatch(l)).toList();
        expect(
          cjkLines,
          isEmpty,
          reason:
              'Residual non-comment CJK lines in $relPath (${cjkLines.length}): ${cjkLines.take(5).toList()}',
        );
      }
    },
  );
}
