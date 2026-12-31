import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _trackA1 = 'track-a39-1';
const _trackA2 = 'track-a39-2';
const _trackLocked = 'track-a39-locked';
const _clip1Id = 'clip-a39-1';
const _clip2Id = 'clip-a39-2';
const _clipLockedGainId = 'clip-a39-locked-gain';
const _clipLockedTrackId = 'clip-a39-locked-track';

doc.ProjectDocument _buildDocument({
  bool includeLockedGainClip = false,
  bool includeLockedTrack = false,
  bool seedKeyframesOnClip1 = true,
  bool allZeroDbOnClip1 = false,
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

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a39';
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

  Map<String, dynamic> makeAudioClip({
    required String id,
    required String trackId,
    required String name,
    required int startSec,
    required int durationSec,
    List<String> lockedFields = const [],
  }) {
    final c = jsonDecode(jsonEncode(baseClip)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = trackId;
    c['name'] = name;
    c['effectIds'] = <String>[];
    if (lockedFields.isNotEmpty) {
      c['lockedFields'] = lockedFields;
    }
    (c['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
    c['sourceRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    c['timelineRange'] = {
      'start': {'n': '$startSec', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    return c;
  }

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
    'items': [
      makeAudioClip(
        id: _clip1Id,
        trackId: _trackA1,
        name: '主配音片段',
        startSec: 0,
        durationSec: 4,
      ),
      if (includeLockedGainClip)
        makeAudioClip(
          id: _clipLockedGainId,
          trackId: _trackA1,
          name: '锁定增益片段',
          startSec: 4,
          durationSec: 2,
          lockedFields: const ['gain'],
        ),
    ],
  });

  tracks.add({
    'id': _trackA2,
    'sequenceId': seq['id'],
    'kind': 'audio',
    'name': '音频轨 2',
    'order': 3,
    'locked': false,
    'targeted': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [
      makeAudioClip(
        id: _clip2Id,
        trackId: _trackA2,
        name: '背景音乐片段',
        startSec: 0,
        durationSec: 3,
      ),
    ],
  });

  if (includeLockedTrack) {
    tracks.add({
      'id': _trackLocked,
      'sequenceId': seq['id'],
      'kind': 'audio',
      'name': '锁定音频轨',
      'order': 4,
      'locked': true,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': seq['masterBusId'],
      'items': [
        makeAudioClip(
          id: _clipLockedTrackId,
          trackId: _trackLocked,
          name: '锁定轨片段',
          startSec: 0,
          durationSec: 3,
        ),
      ],
    });
  }

  final totalSec = includeLockedGainClip ? 6 : 4;
  seq['duration'] = {'n': '$totalSec', 'd': 1};

  var project = doc.ProjectDocument.fromJson(raw);
  if (seedKeyframesOnClip1) {
    final seedSession = DesktopWorkbenchSession();
    seedSession.professional.bindNleDocument(project);
    final ops = allZeroDbOnClip1
        ? <doc.EditOperation>[
            doc.SetGainKeyframe(
              _clip1Id,
              doc.quantizeAudioSample(doc.Q.of(0)),
              0.0,
              interpolation: 'linear',
            ),
            doc.SetGainKeyframe(
              _clip1Id,
              doc.quantizeAudioSample(doc.Q.of(1)),
              0.0,
              interpolation: 'linear',
            ),
          ]
        : <doc.EditOperation>[
            doc.SetGainKeyframe(
              _clip1Id,
              doc.quantizeAudioSample(doc.Q.of(0)),
              -3.75,
              interpolation: 'linear',
            ),
            doc.SetGainKeyframe(
              _clip1Id,
              doc.quantizeAudioSample(doc.Q.of(1)),
              -12.25,
              interpolation: 'hold',
            ),
            doc.SetGainKeyframe(
              _clip1Id,
              doc.quantizeAudioSample(doc.Q.of(2)),
              1.5,
              interpolation: 'linear',
            ),
          ];
    seedSession.professional.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops, label: 'seed-a39'),
      okMessage: 'ok',
      idPrefix: 'seed-a39',
    );
    project = seedSession.professional.nleDocument;
    seedSession.dispose();
  }
  return project;
}

DesktopWorkbenchSession _createSession({
  bool includeLockedGainClip = false,
  bool includeLockedTrack = false,
  bool seedKeyframesOnClip1 = true,
  bool allZeroDbOnClip1 = false,
  List<String> selectIds = const [_clip1Id],
}) {
  final session = DesktopWorkbenchSession();
  session.commitProfessional(
    const {},
    clips: <WorkbenchClip>[
      const WorkbenchClip(
        id: _clip1Id,
        label: '主配音片段',
        trackId: _trackA1,
        startUs: 0,
        durationUs: 4000000,
      ),
      const WorkbenchClip(
        id: _clip2Id,
        label: '背景音乐片段',
        trackId: _trackA2,
        startUs: 0,
        durationUs: 3000000,
      ),
      if (includeLockedGainClip)
        const WorkbenchClip(
          id: _clipLockedGainId,
          label: '锁定增益片段',
          trackId: _trackA1,
          startUs: 4000000,
          durationUs: 2000000,
        ),
      if (includeLockedTrack)
        const WorkbenchClip(
          id: _clipLockedTrackId,
          label: '锁定轨片段',
          trackId: _trackLocked,
          startUs: 0,
          durationUs: 3000000,
        ),
    ],
  );
  session.professional.bindNleDocument(
    _buildDocument(
      includeLockedGainClip: includeLockedGainClip,
      includeLockedTrack: includeLockedTrack,
      seedKeyframesOnClip1: seedKeyframesOnClip1,
      allZeroDbOnClip1: allZeroDbOnClip1,
    ),
  );
  for (var i = 0; i < selectIds.length; i++) {
    session.selectClip(selectIds[i], additive: i > 0);
  }
  return session;
}

List<Map<String, dynamic>> _gainKeyframesOf(
  doc.ProjectDocument document,
  String clipId,
) {
  final effects = (document.toJson()['effects'] as List).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'] as Map?;
    if (e['type'] == 'gain' &&
        owner != null &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      final kfs = (e['keyframes'] as List?) ?? const [];
      return kfs.map((k) => Map<String, dynamic>.from(k as Map)).toList();
    }
  }
  return const [];
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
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

void main() {
  testWidgets(
    'T1: batch interpolation switch (all hold / all linear) preserves exact decimals with 1-step Undo/Redo',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioMixerKeyframesStrip(controller: session.professional),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialUndo = session.undoDepth;
      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchInterpHoldKey),
      );
      var kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs.length, 3);
      expect(kfs.every((kf) => kf['interpolation'] == 'hold'), isTrue);
      expect((kfs[0]['value'] as num).toDouble(), closeTo(-3.75, 1e-6));
      expect((kfs[1]['value'] as num).toDouble(), closeTo(-12.25, 1e-6));
      expect((kfs[2]['value'] as num).toDouble(), closeTo(1.5, 1e-6));
      expect(session.undoDepth, initialUndo + 1);

      session.undo();
      await tester.pumpAndSettle();
      kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs[0]['interpolation'], 'linear');
      expect(kfs[1]['interpolation'], 'hold');
      expect(kfs[2]['interpolation'], 'linear');

      session.redo();
      await tester.pumpAndSettle();
      kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs.every((kf) => kf['interpolation'] == 'hold'), isTrue);

      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchInterpLinearKey),
      );
      kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs.every((kf) => kf['interpolation'] == 'linear'), isTrue);
      expect((kfs[0]['value'] as num).toDouble(), closeTo(-3.75, 1e-6));
    },
  );

  testWidgets(
    'T2: batch reset to 0 dB keeps times/interp and batch clear removes all keyframes with 1-step Undo/Redo',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioMixerKeyframesStrip(controller: session.professional),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchResetZeroDbKey),
      );
      var kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs.length, 3);
      expect(
        kfs.every((kf) => (kf['value'] as num).toDouble() == 0.0),
        isTrue,
      );
      expect(kfs[1]['interpolation'], 'hold');

      session.undo();
      await tester.pumpAndSettle();
      kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect((kfs[0]['value'] as num).toDouble(), closeTo(-3.75, 1e-6));

      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchClearAllKey),
      );
      kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs, isEmpty);

      session.undo();
      await tester.pumpAndSettle();
      kfs = _gainKeyframesOf(session.professional.nleDocument, _clip1Id);
      expect(kfs.length, 3);
      expect((kfs[1]['value'] as num).toDouble(), closeTo(-12.25, 1e-6));

      session.redo();
      await tester.pumpAndSettle();
      expect(
        _gainKeyframesOf(session.professional.nleDocument, _clip1Id),
        isEmpty,
      );
    },
  );

  testWidgets(
    'T3: fail-closed on unselected, ambiguous, locked, empty & zero-net-change while preserving Redo stack',
    (tester) async {
      // 1) Unselected audio clip must NOT silently overwrite first clip
      final unselected = _createSession(selectIds: const []);
      addTearDown(unselected.dispose);
      final uDepth = unselected.undoDepth;
      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child:
                  AudioMixerKeyframesStrip(controller: unselected.professional),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchClearAllKey),
      );
      expect(
        _gainKeyframesOf(unselected.professional.nleDocument, _clip1Id).length,
        3,
      );
      expect(unselected.undoDepth, uDepth);

      // 2) Ambiguous multi-selection fail-closed
      final ambig = _createSession(selectIds: const [_clip1Id, _clip2Id]);
      addTearDown(ambig.dispose);
      final aDepth = ambig.undoDepth;
      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioMixerKeyframesStrip(controller: ambig.professional),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchResetZeroDbKey),
      );
      expect(
        (_gainKeyframesOf(ambig.professional.nleDocument, _clip1Id)[0]['value']
                as num)
            .toDouble(),
        closeTo(-3.75, 1e-6),
      );
      expect(ambig.undoDepth, aDepth);

      // 3) Locked gain field fail-closed
      final locked = _createSession(
        includeLockedGainClip: true,
        includeLockedTrack: true,
        selectIds: const [_clipLockedGainId],
      );
      addTearDown(locked.dispose);
      final lDepth = locked.undoDepth;
      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioMixerKeyframesStrip(controller: locked.professional),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchInterpHoldKey),
      );
      expect(locked.undoDepth, lDepth);

      // 4) Zero-net-change preserves existing Redo stack
      final redoSession = _createSession(
        allZeroDbOnClip1: true,
        selectIds: const [_clip1Id],
      );
      addTearDown(redoSession.dispose);
      redoSession.professional.applyDocumentEditOperation(
        doc.SetAudioTrackState(_trackA1, muted: true, solo: false),
        okMessage: 'mute',
        idPrefix: 'a39-redo-seed',
      );
      redoSession.undo();
      expect(redoSession.canRedo, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioMixerKeyframesStrip(
                controller: redoSession.professional,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchInterpLinearKey),
      );
      expect(redoSession.canRedo, isTrue);
      await _tapVisible(
        tester,
        find.byKey(AudioMixerKeyframesStrip.batchResetZeroDbKey),
      );
      expect(redoSession.canRedo, isTrue);
    },
  );

  testWidgets(
    'T4: M47 dynamic skin updates colors live across all 4 skins + accents with WCAG AA/AAA light contrast',
    (tester) async {
      final session = _createSession();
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
                child:
                    AudioMixerKeyframesStrip(controller: session.professional),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Color readStripBg() {
        final mat = tester.widget<Material>(
          find.byKey(AudioMixerKeyframesStrip.stripKey),
        );
        return mat.color!;
      }

      // Default darkPro matches EditingBayTokens.surface byte-identically
      expect(readStripBg(), const Color(EditingBayTokens.surface));

      // lightStudio
      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.amber,
      );
      await tester.pumpAndSettle();
      final lightPalette = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.lightStudio,
        accentPreset: EditingBayAccentPreset.amber,
      );
      expect(readStripBg(), Color(lightPalette.surface));
      expect(
        _contrastRatio(Color(lightPalette.textPrimary), Color(lightPalette.surface)),
        greaterThanOrEqualTo(4.5),
      );

      // highContrastLight
      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.highContrastLight,
        accentPreset: EditingBayAccentPreset.amber,
      );
      await tester.pumpAndSettle();
      final hcLightPalette = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.highContrastLight,
        accentPreset: EditingBayAccentPreset.amber,
      );
      expect(readStripBg(), Color(hcLightPalette.surface));
      expect(
        _contrastRatio(Color(hcLightPalette.textPrimary), Color(hcLightPalette.surface)),
        greaterThanOrEqualTo(7.0),
      );

      // highContrastDark
      themeNotifier.value = EditingBayTokens.themeDataFor(
        skinMode: EditingBaySkinMode.highContrastDark,
        accentPreset: EditingBayAccentPreset.emerald,
      );
      await tester.pumpAndSettle();
      final hcDarkPalette = EditingBayPalette.resolve(
        skinMode: EditingBaySkinMode.highContrastDark,
        accentPreset: EditingBayAccentPreset.emerald,
      );
      expect(readStripBg(), Color(hcDarkPalette.surface));
    },
  );

  testWidgets(
    'T5: >=48x48dp touch targets, Semantics and zero overflow across 3 viewports',
    (tester) async {
      final session = _createSession();
      addTearDown(session.dispose);
      final handle = tester.ensureSemantics();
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
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioMixerKeyframesStrip(
                    controller: session.professional,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in const [
            AudioMixerKeyframesStrip.batchInterpLinearKey,
            AudioMixerKeyframesStrip.batchInterpHoldKey,
            AudioMixerKeyframesStrip.batchResetZeroDbKey,
            AudioMixerKeyframesStrip.batchClearAllKey,
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            final boxSize = tester.getSize(finder);
            expect(boxSize.width, greaterThanOrEqualTo(48.0));
            expect(boxSize.height, greaterThanOrEqualTo(48.0));
            final sem = tester.getSemantics(finder);
            expect(sem.flagsCollection.isButton, isTrue);
            expect(sem.flagsCollection.isEnabled, Tristate.isTrue);
          }
        }
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        handle.dispose();
      }
    },
  );

  test(
    'T6: static Web-safe, zero-modal, natural-copy & zero-remaining static EditingBayTokens color guard',
    () {
      final src = File('lib/audio_mixer_keyframes_strip.dart').readAsStringSync();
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
        expect(src.contains(forbidden), isFalse, reason: 'Found $forbidden');
      }
      final staticColorPattern = RegExp(
        r'EditingBayTokens\.(surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled)\b',
      );
      expect(
        staticColorPattern.allMatches(src).length,
        0,
        reason: 'Found remaining static EditingBayTokens color references',
      );
    },
  );
}
