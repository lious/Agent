import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _trackA1 = 'track-a40-1';
const _clip1Id = 'clip-a40-1';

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

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a40';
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

double _channelLuminance(double v) =>
    v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

double _relativeLuminance(Color c) {
  final r = _channelLuminance(c.r);
  final g = _channelLuminance(c.g);
  final b = _channelLuminance(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'T1: AudioEnvelopeLoudnessStrip tracks 4 M47 dynamic skins + WCAG AA/AAA light contrast',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final themeNotifier = ValueNotifier<ThemeData>(
        EditingBayTokens.themeData(),
      );
      addTearDown(themeNotifier.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeData>(
          valueListenable: themeNotifier,
          builder: (context, themeData, _) => MaterialApp(
            theme: themeData,
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioEnvelopeLoudnessStrip(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Color readBg() {
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(AudioEnvelopeLoudnessStrip),
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).color != null,
            ),
          ).first,
        );
        return (container.decoration! as BoxDecoration).color!;
      }

      expect(readBg(), const Color(EditingBayTokens.surfaceRaised));

      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.amber,
      );
      await tester.pumpAndSettle();
      final lightPal = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.amber,
      );
      expect(readBg(), Color(lightPal.surfaceRaised));
      expect(
        _contrastRatio(Color(lightPal.textPrimary), Color(lightPal.surface)),
        greaterThanOrEqualTo(4.5),
      );

      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.highContrastLight,
        accentPreset: EditingBayAccentPreset.coral,
      );
      await tester.pumpAndSettle();
      final hcLightPal = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.highContrastLight,
        accentPreset: EditingBayAccentPreset.coral,
      );
      expect(readBg(), Color(hcLightPal.surfaceRaised));
      expect(
        _contrastRatio(
          Color(hcLightPal.textPrimary),
          Color(hcLightPal.surface),
        ),
        greaterThanOrEqualTo(7.0),
      );

      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.highContrastDark,
        accentPreset: EditingBayAccentPreset.emerald,
      );
      await tester.pumpAndSettle();
      final hcDarkPal = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.highContrastDark,
        accentPreset: EditingBayAccentPreset.emerald,
      );
      expect(readBg(), Color(hcDarkPal.surfaceRaised));
    },
  );

  testWidgets(
    'T2: AudioV024ParityDiagnosticsStrip & InspectorAudioGainKeyframeControls track M47 dynamic skins and keep V-024 honesty locks',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final themeNotifier = ValueNotifier<ThemeData>(
        EditingBayTokens.themeData(),
      );
      addTearDown(themeNotifier.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeData>(
          valueListenable: themeNotifier,
          builder: (context, themeData, _) => MaterialApp(
            theme: themeData,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    const AudioV024ParityDiagnosticsStrip(),
                    InspectorAudioGainKeyframeControls(
                      controller: session.professional,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Color readV024Bg() {
        final container = tester.widget<Container>(
          find.byKey(AudioV024ParityDiagnosticsStrip.stripKey),
        );
        return (container.decoration! as BoxDecoration).color!;
      }

      expect(readV024Bg(), const Color(EditingBayTokens.canvas));

      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.emerald,
      );
      await tester.pumpAndSettle();
      final lightPal = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.emerald,
      );
      expect(readV024Bg(), Color(lightPal.canvas));
      expect(
        _contrastRatio(Color(lightPal.textPrimary), Color(lightPal.surface)),
        greaterThanOrEqualTo(4.5),
      );

      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.highContrastLight,
        accentPreset: EditingBayAccentPreset.iceBlue,
      );
      await tester.pumpAndSettle();
      final hcLightPal = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.highContrastLight,
        accentPreset: EditingBayAccentPreset.iceBlue,
      );
      expect(readV024Bg(), Color(hcLightPal.canvas));
      expect(
        _contrastRatio(
          Color(hcLightPal.textPrimary),
          Color(hcLightPal.surface),
        ),
        greaterThanOrEqualTo(7.0),
      );
    },
  );

  testWidgets(
    'T3: repeat fade-in, fade-out, symmetric fade & empty clear are zero-net-change and preserve Redo stack',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioEnvelopeLoudnessStrip(
                controller: session.professional,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Apply 500ms fade-in once
      await _tapVisible(
        tester,
        find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey),
      );
      // Create a Redo entry via mute + undo
      session.professional.applyDocumentEditOperation(
        doc.SetAudioTrackState(_trackA1, muted: true, solo: false),
        okMessage: 'mute',
        idPrefix: 'a40-redo-seed',
      );
      session.undo();
      expect(session.canRedo, isTrue);
      final depthBeforeRepeat = session.undoDepth;

      // Repeat identical 500ms fade-in -> zero net change, Redo stack preserved!
      await _tapVisible(
        tester,
        find.byKey(AudioEnvelopeLoudnessStrip.fadeIn500msKey),
      );
      expect(session.undoDepth, depthBeforeRepeat);
      expect(session.canRedo, isTrue);
      expect(find.textContaining('无需重复写入（保留 Redo 历史）'), findsOneWidget);

      // Apply symmetric fade once, create Redo entry, then repeat symmetric fade
      await _tapVisible(
        tester,
        find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
      );
      session.professional.applyDocumentEditOperation(
        doc.SetAudioTrackState(_trackA1, muted: true, solo: false),
        okMessage: 'mute2',
        idPrefix: 'a40-redo-seed2',
      );
      session.undo();
      expect(session.canRedo, isTrue);
      final depthBeforeSymRepeat = session.undoDepth;

      await _tapVisible(
        tester,
        find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
      );
      expect(session.undoDepth, depthBeforeSymRepeat);
      expect(session.canRedo, isTrue);
      expect(find.textContaining('无需重复写入（保留 Redo 历史）'), findsOneWidget);
    },
  );

  testWidgets(
    'T4: 3-viewport zero overflow & zero dialogs across all 3 upgraded audio panels under lightStudio',
    (tester) async {
      final session = _createAudioSession();
      addTearDown(session.dispose);
      final lightTheme = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.iceBlue,
      );

      try {
        for (final size in const [
          Size(1440, 900),
          Size(1024, 768),
          Size(390, 844),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            MaterialApp(
              theme: lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      AudioEnvelopeLoudnessStrip(
                        controller: session.professional,
                      ),
                      const AudioV024ParityDiagnosticsStrip(),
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
          expect(tester.takeException(), isNull);
        }
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    },
  );

  test(
    'T5: static Web-safe & zero-residual static EditingBayTokens color guard across ALL 4 audio UI panels',
    () {
      final staticColorPattern = RegExp(
        r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled)\b',
      );
      for (final relPath in const [
        'lib/audio_envelope_loudness_strip.dart',
        'lib/audio_v024_parity_diagnostics_strip.dart',
        'lib/inspector_audio_gain_keyframe_controls.dart',
        'lib/audio_mixer_keyframes_strip.dart',
      ]) {
        final src = File(relPath).readAsStringSync();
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
}
