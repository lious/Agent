import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _clipLongId = 'clip-a36-long';
const _clipShortId = 'clip-a36-short';
const _clipLockedGainId = 'clip-a36-locked-gain';
const _trackAudioId = 'track-a36-audio';
const _trackLockedId = 'track-a36-locked';

doc.Q _qZero() => doc.Q(BigInt.zero, BigInt.one);

doc.ProjectDocument _buildDocument({
  int longDurationSec = 4,
  int shortDurationMs = 800,
  bool includeLockedTrack = false,
  bool includeLockedGainClip = false,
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

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a36';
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
    required int startMs,
    required int durationMs,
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
    final durQ = doc.Q(BigInt.from(durationMs), BigInt.from(1000));
    final startQ = doc.Q(BigInt.from(startMs), BigInt.from(1000));
    c['sourceRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': durQ.n.toString(), 'd': durQ.d.toInt()},
    };
    c['timelineRange'] = {
      'start': {'n': startQ.n.toString(), 'd': startQ.d.toInt()},
      'duration': {'n': durQ.n.toString(), 'd': durQ.d.toInt()},
    };
    return c;
  }

  final items = <Map<String, dynamic>>[
    makeAudioClip(
      id: _clipLongId,
      trackId: _trackAudioId,
      name: '长音频片段',
      startMs: 0,
      durationMs: longDurationSec * 1000,
    ),
    makeAudioClip(
      id: _clipShortId,
      trackId: _trackAudioId,
      name: '短音频片段',
      startMs: longDurationSec * 1000,
      durationMs: shortDurationMs,
    ),
    if (includeLockedGainClip)
      makeAudioClip(
        id: _clipLockedGainId,
        trackId: _trackAudioId,
        name: '增益锁定片段',
        startMs: longDurationSec * 1000 + shortDurationMs,
        durationMs: 2000,
        lockedFields: const ['gain'],
      ),
  ];

  tracks.add({
    'id': _trackAudioId,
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
    'items': items,
  });

  if (includeLockedTrack) {
    tracks.add({
      'id': _trackLockedId,
      'sequenceId': seq['id'],
      'kind': 'audio',
      'name': '锁定音频轨',
      'order': 3,
      'locked': true,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': seq['masterBusId'],
      'items': [
        makeAudioClip(
          id: 'clip-a36-locked-track',
          trackId: _trackLockedId,
          name: '锁定轨片段',
          startMs: 0,
          durationMs: 2000,
        ),
      ],
    });
  }

  final totalAudioMs = longDurationSec * 1000 +
      shortDurationMs +
      (includeLockedGainClip ? 2000 : 0);
  final seqDurQ = doc.Q(BigInt.from(totalAudioMs > 3000 ? totalAudioMs : 3000), BigInt.from(1000));
  seq['duration'] = {'n': seqDurQ.n.toString(), 'd': seqDurQ.d.toInt()};
  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _createSession({
  int longDurationSec = 4,
  int shortDurationMs = 800,
  bool includeLockedTrack = false,
  bool includeLockedGainClip = false,
}) {
  final session = DesktopWorkbenchSession();
  final clips = <WorkbenchClip>[
    WorkbenchClip(
      id: _clipLongId,
      label: '长音频片段',
      trackId: _trackAudioId,
      startUs: 0,
      durationUs: longDurationSec * 1000000,
    ),
    WorkbenchClip(
      id: _clipShortId,
      label: '短音频片段',
      trackId: _trackAudioId,
      startUs: longDurationSec * 1000000,
      durationUs: shortDurationMs * 1000,
    ),
    if (includeLockedGainClip)
      WorkbenchClip(
        id: _clipLockedGainId,
        label: '增益锁定片段',
        trackId: _trackAudioId,
        startUs: longDurationSec * 1000000 + shortDurationMs * 1000,
        durationUs: 2000000,
      ),
  ];
  session.commitProfessional(const {}, clips: clips);
  session.professional.bindNleDocument(
    _buildDocument(
      longDurationSec: longDurationSec,
      shortDurationMs: shortDurationMs,
      includeLockedTrack: includeLockedTrack,
      includeLockedGainClip: includeLockedGainClip,
    ),
  );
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

doc.Q _parseQ(Map<String, dynamic> raw) {
  return doc.Q(
    BigInt.parse(raw['n'].toString()),
    BigInt.parse(raw['d'].toString()),
  );
}

bool _syncLockOf(doc.ProjectDocument document, String trackId) {
  final seq = (document.toJson()['sequences'] as List).first as Map;
  final tracks = (seq['tracks'] as List).cast<Map>();
  return tracks.firstWhere((t) => t['id'] == trackId)['syncLock'] == true;
}

Widget _wrapStrip(
  ProfessionalWorkbenchController controller, {
  Size viewport = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: viewport),
      child: Scaffold(
        body: SingleChildScrollView(
          child: AudioEnvelopeLoudnessStrip(controller: controller),
        ),
      ),
    ),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice A36: AudioEnvelopeLoudnessStrip custom & symmetric fade', () {
    test('T1: planSymmetricFadeKeyframes pure math, overlap clamp & single peak', () {
      final standard = AudioEnvelopeLoudnessStrip.planSymmetricFadeKeyframes(
        clipDuration: doc.Q(BigInt.from(4), BigInt.one),
        fadeIn: doc.Q(BigInt.from(500), BigInt.from(1000)),
        fadeOut: doc.Q(BigInt.from(500), BigInt.from(1000)),
      );
      expect(standard.clampedForOverlap, isFalse);
      expect(standard.points.length, 4);
      expect(standard.points[0].localTime, doc.quantizeAudioSample(_qZero()));
      expect(standard.points[0].valueDb, -60.0);
      expect(
        standard.points[1].localTime,
        doc.quantizeAudioSample(doc.Q(BigInt.from(1), BigInt.from(2))),
      );
      expect(standard.points[1].valueDb, 0.0);
      expect(
        standard.points[2].localTime,
        doc.quantizeAudioSample(doc.Q(BigInt.from(7), BigInt.from(2))),
      );
      expect(standard.points[2].valueDb, 0.0);
      expect(
        standard.points[3].localTime,
        doc.quantizeAudioSample(doc.Q(BigInt.from(4), BigInt.one)),
      );
      expect(standard.points[3].valueDb, -60.0);

      final overlap = AudioEnvelopeLoudnessStrip.planSymmetricFadeKeyframes(
        clipDuration: doc.Q(BigInt.from(800), BigInt.from(1000)),
        fadeIn: doc.Q(BigInt.from(600), BigInt.from(1000)),
        fadeOut: doc.Q(BigInt.from(600), BigInt.from(1000)),
      );
      expect(overlap.clampedForOverlap, isTrue);
      expect(overlap.points.length, 3);
      expect(overlap.points[0].valueDb, -60.0);
      expect(overlap.points[1].valueDb, 0.0);
      expect(
        overlap.points[1].localTime,
        doc.quantizeAudioSample(doc.Q(BigInt.from(400), BigInt.from(1000))),
      );
      expect(overlap.points[2].valueDb, -60.0);
      for (var i = 1; i < overlap.points.length; i++) {
        expect(
          overlap.points[i].localTime > overlap.points[i - 1].localTime,
          isTrue,
        );
      }

      final asym = AudioEnvelopeLoudnessStrip.planSymmetricFadeKeyframes(
        clipDuration: doc.Q(BigInt.from(900), BigInt.from(1000)),
        fadeIn: doc.Q(BigInt.from(600), BigInt.from(1000)),
        fadeOut: doc.Q(BigInt.from(1200), BigInt.from(1000)),
      );
      expect(asym.clampedForOverlap, isTrue);
      expect(asym.points.length, 3);
      expect(
        asym.points[1].localTime,
        doc.quantizeAudioSample(doc.Q(BigInt.from(300), BigInt.from(1000))),
      );

      final zeroDur = AudioEnvelopeLoudnessStrip.planSymmetricFadeKeyframes(
        clipDuration: _qZero(),
        fadeIn: doc.Q(BigInt.from(500), BigInt.from(1000)),
        fadeOut: doc.Q(BigInt.from(500), BigInt.from(1000)),
      );
      expect(zeroDur.points, isEmpty);
    });

    testWidgets(
      'T2: custom fade stepper 100ms-10000ms bounds, single-side custom fade & 1-step Undo/Redo',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        expect(
          find.byKey(AudioEnvelopeLoudnessStrip.customFadeValueKey),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.customFadeValueKey),
              matching: find.byType(Text),
            ),
          ).data,
          contains('0.5s'),
        );

        for (var i = 0; i < 6; i++) {
          await _tapVisible(
            tester,
            find.byKey(AudioEnvelopeLoudnessStrip.customFadeMinusKey),
          );
        }
        expect(
          tester.widget<Text>(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.customFadeValueKey),
              matching: find.byType(Text),
            ),
          ).data,
          contains('0.1s'),
        );

        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.customFadePlusKey),
        );
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.customFadePlusKey),
        );
        expect(
          tester.widget<Text>(
            find.descendant(
              of: find.byKey(AudioEnvelopeLoudnessStrip.customFadeValueKey),
              matching: find.byType(Text),
            ),
          ).data,
          contains('0.3s'),
        );

        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applyCustomFadeInKey),
        );
        final kfs = _gainKeyframesOf(controller.nleDocument, _clipLongId);
        expect(kfs.length, 2);
        expect(
          _parseQ(kfs[1]['localTime'] as Map<String, dynamic>),
          doc.quantizeAudioSample(doc.Q(BigInt.from(300), BigInt.from(1000))),
        );
        expect(_syncLockOf(controller.nleDocument, _trackAudioId), isFalse);

        session.undo();
        await tester.pumpAndSettle();
        expect(_gainKeyframesOf(controller.nleDocument, _clipLongId), isEmpty);
        session.redo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesOf(controller.nleDocument, _clipLongId).length,
          2,
        );

        session.selectClip(_clipShortId);
        await tester.pumpAndSettle();
        for (var i = 0; i < 7; i++) {
          await _tapVisible(
            tester,
            find.byKey(AudioEnvelopeLoudnessStrip.customFadePlusKey),
          );
        }
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applyCustomFadeOutKey),
        );
        final shortKfs = _gainKeyframesOf(controller.nleDocument, _clipShortId);
        expect(shortKfs.length, 2);
        expect(
          _parseQ(shortKfs[0]['localTime'] as Map<String, dynamic>),
          doc.quantizeAudioSample(_qZero()),
        );
        expect(
          _parseQ(shortKfs[1]['localTime'] as Map<String, dynamic>),
          doc.quantizeAudioSample(doc.Q(BigInt.from(800), BigInt.from(1000))),
        );
      },
    );

    testWidgets(
      'T3: symmetric fade writes 4 points on long clip, clamps to 3 points on short clip, 1-step Undo/Redo',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
        );
        final longKfs = _gainKeyframesOf(controller.nleDocument, _clipLongId);
        expect(longKfs.length, 4);
        expect(longKfs[0]['value'], -60.0);
        expect(longKfs[1]['value'], 0.0);
        expect(longKfs[2]['value'], 0.0);
        expect(longKfs[3]['value'], -60.0);

        session.undo();
        await tester.pumpAndSettle();
        expect(_gainKeyframesOf(controller.nleDocument, _clipLongId), isEmpty);
        session.redo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesOf(controller.nleDocument, _clipLongId).length,
          4,
        );

        session.selectClip(_clipShortId);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
        );
        final shortKfs = _gainKeyframesOf(controller.nleDocument, _clipShortId);
        expect(shortKfs.length, 3);
        expect(shortKfs[0]['value'], -60.0);
        expect(shortKfs[1]['value'], 0.0);
        expect(
          _parseQ(shortKfs[1]['localTime'] as Map<String, dynamic>),
          doc.quantizeAudioSample(doc.Q(BigInt.from(400), BigInt.from(1000))),
        );
        expect(shortKfs[2]['value'], -60.0);
        expect(find.textContaining('按片段时长防重叠缩放'), findsOneWidget);

        session.undo();
        await tester.pumpAndSettle();
        expect(
          _gainKeyframesOf(controller.nleDocument, _clipShortId),
          isEmpty,
        );
      },
    );

    testWidgets(
      'T4: fail-closed on non-audio track, multi-select ambiguity, locked track & locked gain field',
      (tester) async {
        final session = _createSession(
          includeLockedTrack: true,
          includeLockedGainClip: true,
        );
        final controller = session.professional;
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        final initialUndo = session.undoDepth;

        final videoTrackId = ((controller.nleDocument.toJson()['sequences']
                    as List)
                .first['tracks'] as List)
            .cast<Map>()
            .firstWhere((t) => t['kind'] == 'video')['id'] as String;
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey(videoTrackId)),
        );
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
        );
        expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsOneWidget);
        expect(session.undoDepth, initialUndo);

        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey(_trackLockedId)),
        );
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
        );
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(session.undoDepth, initialUndo);

        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.trackChipKey(_trackAudioId)),
        );
        session.selectClip(_clipLongId);
        session.selectClip(_clipShortId, additive: true);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
        );
        expect(find.textContaining('AMBIGUOUS_AUDIO_SELECTION'), findsWidgets);
        expect(session.undoDepth, initialUndo);

        session.selectClip(_clipLockedGainId);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
        );
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(
          _gainKeyframesOf(controller.nleDocument, _clipLockedGainId),
          isEmpty,
        );
        expect(session.undoDepth, initialUndo);
      },
    );

    testWidgets(
      'T5: 3-viewport zero overflow, >=48dp touch targets, semantics & static Web-safe redlines',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        addTearDown(session.dispose);

        for (final vp in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapStrip(controller, viewport: vp));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in const [
            AudioEnvelopeLoudnessStrip.customFadeMinusKey,
            AudioEnvelopeLoudnessStrip.customFadePlusKey,
            AudioEnvelopeLoudnessStrip.applyCustomFadeInKey,
            AudioEnvelopeLoudnessStrip.applyCustomFadeOutKey,
            AudioEnvelopeLoudnessStrip.applySymmetricFadeKey,
          ]) {
            final size = tester.getSize(find.byKey(key));
            expect(size.width, greaterThanOrEqualTo(48.0));
            expect(size.height, greaterThanOrEqualTo(48.0));
          }
        }

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_wrapStrip(controller));
          await tester.pumpAndSettle();
          final node = tester.getSemantics(
            find.byKey(AudioEnvelopeLoudnessStrip.applySymmetricFadeKey),
          );
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.flagsCollection.isEnabled, Tristate.isTrue);
        } finally {
          handle.dispose();
        }

        final src = File('lib/audio_envelope_loudness_strip.dart')
            .readAsStringSync();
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
            reason: 'Forbidden: $forbidden',
          );
        }
      },
    );
  });
}
