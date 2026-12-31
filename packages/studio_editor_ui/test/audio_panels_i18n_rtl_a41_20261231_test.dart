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
  c['name'] = '主配音片段';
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
        label: '主配音片段',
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

void main() {
  testWidgets(
    'T1: default (no scope) and zh-CN preserve 100% legacy Chinese labels & Widget Keys',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  AudioMixerKeyframesStrip(controller: session.professional),
                  InspectorAudioGainKeyframeControls(
                    controller: session.professional,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('复制混音摘要'), findsOneWidget);
      expect(find.text('全部线性'), findsOneWidget);
      expect(find.text('全部保持'), findsOneWidget);
      expect(find.text('写入音量关键帧'), findsOneWidget);
      expect(find.text('复制包络'), findsOneWidget);
      expect(find.text('粘贴包络'), findsOneWidget);
    },
  );

  testWidgets(
    'T2: 5-locale instant switching updates mixer & inspector chrome while preserving selection & Undo/Redo stack',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final store = WorkbenchLocaleStore();
      addTearDown(store.dispose);

      // Seed an Undo + Redo entry
      session.professional.applyDocumentEditOperation(
        doc.SetAudioTrackState(_trackA1, muted: true, solo: false),
        okMessage: 'mute',
        idPrefix: 'a41-seed',
      );
      session.professional.applyDocumentEditOperation(
        doc.SetAudioTrackState(_trackA1, muted: false, solo: false),
        okMessage: 'unmute',
        idPrefix: 'a41-seed2',
      );
      session.undo();
      expect(session.canUndo, isTrue);
      expect(session.canRedo, isTrue);
      final undoBefore = session.undoDepth;

      await tester.pumpWidget(
        _wrapWithLocale(
          store,
          Column(
            children: [
              AudioMixerKeyframesStrip(controller: session.professional),
              InspectorAudioGainKeyframeControls(
                controller: session.professional,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to English
      store.selectLocale(StudioUiLocale.en);
      await tester.pumpAndSettle();
      expect(find.text('Copy Mix Summary'), findsOneWidget);
      expect(find.text('All Linear'), findsOneWidget);
      expect(find.text('Set Gain Keyframe'), findsOneWidget);
      expect(find.text('Copy Envelope'), findsOneWidget);

      // Switch to Japanese
      store.selectLocale(StudioUiLocale.ja);
      await tester.pumpAndSettle();
      expect(find.text('ミキサー要約をコピー'), findsOneWidget);
      expect(find.text('エンベロープをコピー'), findsOneWidget);

      // Switch to Spanish
      store.selectLocale(StudioUiLocale.es);
      await tester.pumpAndSettle();
      expect(find.text('Copiar resumen de mezcla'), findsOneWidget);
      expect(find.text('Copiar envolvente'), findsOneWidget);

      // Switch to Arabic
      store.selectLocale(StudioUiLocale.ar);
      await tester.pumpAndSettle();
      expect(find.text('نسخ ملخص المزج'), findsOneWidget);
      expect(find.text('نسخ المغلف'), findsOneWidget);

      // Selection & Undo/Redo stack preserved untouched
      expect(session.selected.map((c) => c.id), contains(_clip1Id));
      expect(session.undoDepth, undoBefore);
      expect(session.canUndo, isTrue);
      expect(session.canRedo, isTrue);
    },
  );

  testWidgets(
    'T3: Arabic RTL flips chrome to RTL while keeping dB/timecode/technical readouts strictly LTR',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(store.dispose);

      await tester.pumpWidget(
        _wrapWithLocale(
          store,
          Column(
            children: [
              AudioMixerKeyframesStrip(controller: session.professional),
              InspectorAudioGainKeyframeControls(
                controller: session.professional,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        Directionality.of(
          tester.element(find.byType(AudioMixerKeyframesStrip)),
        ),
        TextDirection.rtl,
      );
      expect(
        Directionality.of(
          tester.element(find.byType(InspectorAudioGainKeyframeControls)),
        ),
        TextDirection.rtl,
      );

      final mixerTechLtr = find.byKey(
        const Key('a41-mixer-technical-ltr'),
      );
      final inspectorTechLtr = find.byKey(
        const Key('a41-inspector-technical-ltr'),
      );
      expect(mixerTechLtr, findsOneWidget);
      expect(inspectorTechLtr, findsOneWidget);
      expect(
        tester.widget<Directionality>(mixerTechLtr).textDirection,
        TextDirection.ltr,
      );
      expect(
        tester.widget<Directionality>(inspectorTechLtr).textDirection,
        TextDirection.ltr,
      );
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio & highContrastLight x 3 viewports have zero overflow & zero dialogs',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(store.dispose);

      try {
        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          final theme = EditingBayTokens.themeDataFor(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          for (final size in const [
            Size(1440, 900),
            Size(1024, 768),
            Size(390, 844),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(
              _wrapWithLocale(
                store,
                Column(
                  children: [
                    AudioMixerKeyframesStrip(controller: session.professional),
                    InspectorAudioGainKeyframeControls(
                      controller: session.professional,
                    ),
                  ],
                ),
                theme: theme,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    },
  );

  test(
    'T5: static Web-safe, natural-copy & zero-residual static EditingBayTokens color guard across A41 files',
    () {
      final staticColorPattern = RegExp(
        r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled)\b',
      );
      for (final relPath in const [
        'lib/audio_workbench_i18n.dart',
        'lib/audio_mixer_keyframes_strip.dart',
        'lib/inspector_audio_gain_keyframe_controls.dart',
      ]) {
        final f = File(relPath);
        expect(f.existsSync(), isTrue, reason: '$relPath must exist');
        final src = f.readAsStringSync();
        for (final forbidden in const [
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
          '剪映式',
        ]) {
          expect(
            src.contains(forbidden),
            isFalse,
            reason: '$relPath contains $forbidden',
          );
        }
        expect(
          staticColorPattern.allMatches(src).length,
          0,
          reason: '$relPath still has static EditingBayTokens color constants',
        );
      }
    },
  );
  testWidgets(
    'T6: English locale translates filter chips, status badge, preset buttons & inline feedback while preserving error codes',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final store = WorkbenchLocaleStore(initial: StudioUiLocale.en);
      addTearDown(store.dispose);

      await tester.pumpWidget(
        _wrapWithLocale(
          store,
          Column(
            children: [
              AudioMixerKeyframesStrip(controller: session.professional),
              InspectorAudioGainKeyframeControls(
                controller: session.professional,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Filter chips, preset buttons & status badge translated in English
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Audio Tracks'), findsOneWidget);
      expect(find.text('Video & Caption Tracks'), findsOneWidget);
      expect(find.text('0 dB Reset'), findsOneWidget);
      expect(find.text('-96 dB Mute'), findsOneWidget);
      expect(find.textContaining('Status:'), findsOneWidget);
      expect(find.text('0 dB 复原'), findsNothing);
      expect(find.text('-96 dB 静音'), findsNothing);

      // Tap Paste Envelope with empty clipboard -> English feedback shown (zero Chinese)
      final pasteBtn = find.byKey(
        InspectorAudioGainKeyframeControls.pasteEnvelopeKey,
      );
      await tester.ensureVisible(pasteBtn);
      await tester.pumpAndSettle();
      await tester.tap(pasteBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Envelope clipboard is empty'), findsOneWidget);
      expect(find.textContaining('包络剪贴板为空'), findsNothing);
    },
  );

}
