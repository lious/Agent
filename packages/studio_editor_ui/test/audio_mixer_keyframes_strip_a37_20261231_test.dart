import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _trackA1 = 'track-a37-1';
const _trackA2 = 'track-a37-2';
const _trackLocked = 'track-a37-locked';
const _clip1Id = 'clip-a37-1';
const _clip2Id = 'clip-a37-2';
const _clipLockedGainId = 'clip-a37-locked-gain';
const _clipLockedTrackId = 'clip-a37-locked-track';

doc.ProjectDocument _buildDocument({
  bool a1Muted = false,
  bool a2Muted = false,
  bool a1Solo = false,
  bool a2Solo = false,
  bool lockedTrackMuted = false,
  bool lockedTrackSolo = false,
  bool includeLockedTrack = false,
  bool includeLockedGainClip = false,
  bool seedKeyframesOnClip1 = false,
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

  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-a37';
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
    'muted': a1Muted,
    'solo': a1Solo,
    'syncLock': false,
    'busId': seq['masterBusId'],
    'items': [
      makeAudioClip(
        id: _clip1Id,
        trackId: _trackA1,
        name: '人声片段',
        startSec: 0,
        durationSec: 3,
      ),
      if (includeLockedGainClip)
        makeAudioClip(
          id: _clipLockedGainId,
          trackId: _trackA1,
          name: '锁定增益片段',
          startSec: 3,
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
    'muted': a2Muted,
    'solo': a2Solo,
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
      'muted': lockedTrackMuted,
      'solo': lockedTrackSolo,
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

  final totalSec = includeLockedGainClip ? 5 : 3;
  seq['duration'] = {'n': '$totalSec', 'd': 1};

  var project = doc.ProjectDocument.fromJson(raw);
  if (seedKeyframesOnClip1) {
    final seedSession = DesktopWorkbenchSession();
    seedSession.professional.bindNleDocument(project);
    seedSession.professional.applyDocumentEditOperation(
      doc.CompoundEditOperation(
        <doc.EditOperation>[
          doc.SetGainKeyframe(
            _clip1Id,
            doc.quantizeAudioSample(doc.Q.of(0)),
            -12.0,
            interpolation: 'linear',
          ),
          doc.SetGainKeyframe(
            _clip1Id,
            doc.quantizeAudioSample(doc.Q.of(1)),
            0.0,
            interpolation: 'hold',
          ),
          doc.SetGainKeyframe(
            _clip1Id,
            doc.quantizeAudioSample(doc.Q.of(2)),
            11.0,
            interpolation: 'linear',
          ),
        ],
        label: 'seed',
      ),
      okMessage: 'ok',
      idPrefix: 'seed',
    );
    project = seedSession.professional.nleDocument;
    seedSession.dispose();
  }
  return project;
}

DesktopWorkbenchSession _createSession({
  bool a1Muted = false,
  bool a2Muted = false,
  bool a1Solo = false,
  bool a2Solo = false,
  bool lockedTrackMuted = false,
  bool lockedTrackSolo = false,
  bool includeLockedTrack = false,
  bool includeLockedGainClip = false,
  bool seedKeyframesOnClip1 = false,
}) {
  final session = DesktopWorkbenchSession();
  session.commitProfessional(
    const {},
    clips: <WorkbenchClip>[
      const WorkbenchClip(
        id: _clip1Id,
        label: '人声片段',
        trackId: _trackA1,
        startUs: 0,
        durationUs: 3000000,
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
          startUs: 3000000,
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
      a1Muted: a1Muted,
      a2Muted: a2Muted,
      a1Solo: a1Solo,
      a2Solo: a2Solo,
      lockedTrackMuted: lockedTrackMuted,
      lockedTrackSolo: lockedTrackSolo,
      includeLockedTrack: includeLockedTrack,
      includeLockedGainClip: includeLockedGainClip,
      seedKeyframesOnClip1: seedKeyframesOnClip1,
    ),
  );
  return session;
}

Map<String, dynamic> _trackOf(doc.ProjectDocument document, String trackId) {
  final seq = (document.toJson()['sequences'] as List).first as Map;
  final tracks = (seq['tracks'] as List).cast<Map>();
  return Map<String, dynamic>.from(
    tracks.firstWhere((t) => t['id'] == trackId),
  );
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
          child: AudioMixerKeyframesStrip(controller: controller),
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
  group('Slice A37: AudioMixerKeyframesStrip batch unmute/unsolo & keyframe offset', () {
    test('T1: pure planners planBatchAudioTrackReset & planBatchKeyframeOffset', () {
      final trackPlan = AudioMixerKeyframesStrip.planBatchAudioTrackReset(
        const <MixerTrackResetCandidate>[
          MixerTrackResetCandidate(
            id: 'v1',
            kind: 'video',
            muted: true,
            solo: true,
            locked: false,
          ),
          MixerTrackResetCandidate(
            id: 'a1',
            kind: 'audio',
            muted: true,
            solo: false,
            locked: false,
          ),
          MixerTrackResetCandidate(
            id: 'a2',
            kind: 'audio',
            muted: true,
            solo: true,
            locked: true,
          ),
        ],
        clearMute: true,
        clearSolo: false,
      );
      expect(trackPlan.targetTrackIds, const <String>['a1']);
      expect(trackPlan.skippedLockedTrackIds, const <String>['a2']);

      final offsetPlan = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
        <MixerKeyframeSample>[
          MixerKeyframeSample(
            localTime: doc.Q.of(0),
            valueDb: -59.0,
            interpolation: 'linear',
          ),
          MixerKeyframeSample(
            localTime: doc.Q.of(1),
            valueDb: 0.0,
            interpolation: 'hold',
          ),
          MixerKeyframeSample(
            localTime: doc.Q.of(2),
            valueDb: 11.0,
            interpolation: 'linear',
          ),
        ],
        deltaDb: 3.0,
      );
      expect(offsetPlan.hasNetChange, isTrue);
      expect(offsetPlan.shifted.length, 3);
      expect(offsetPlan.shifted[0].valueDb, -56.0);
      expect(offsetPlan.shifted[1].valueDb, 3.0);
      expect(offsetPlan.shifted[1].interpolation, 'hold');
      expect(offsetPlan.shifted[2].valueDb, 12.0);
      expect(offsetPlan.clampedCount, 1);

      // Low-gain (-80 dB) & sub-0.1 dB precision must not be rounded or clamped at -60 dB.
      final lowPrecisionSamples = <MixerKeyframeSample>[
        MixerKeyframeSample(
          localTime: doc.Q.of(0),
          valueDb: -80.0,
          interpolation: 'linear',
        ),
        MixerKeyframeSample(
          localTime: doc.Q.of(1),
          valueDb: -6.25,
          interpolation: 'hold',
        ),
        MixerKeyframeSample(
          localTime: doc.Q.of(2),
          valueDb: -3.14,
          interpolation: 'linear',
        ),
      ];
      final lowMinus = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
        lowPrecisionSamples,
        deltaDb: -3.0,
      );
      expect(lowMinus.hasNetChange, isTrue);
      expect(lowMinus.clampedCount, 0);
      expect(lowMinus.shifted[0].valueDb, closeTo(-83.0, 1e-9));
      expect(lowMinus.shifted[1].valueDb, closeTo(-9.25, 1e-9));
      expect(lowMinus.shifted[2].valueDb, closeTo(-6.14, 1e-9));

      final lowPlus = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
        lowPrecisionSamples,
        deltaDb: 3.0,
      );
      final roundTrip = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
        lowPlus.shifted,
        deltaDb: -3.0,
      );
      expect(roundTrip.clampedCount, 0);
      expect(roundTrip.shifted[0].valueDb, closeTo(-80.0, 1e-9));
      expect(roundTrip.shifted[1].valueDb, closeTo(-6.25, 1e-9));
      expect(roundTrip.shifted[2].valueDb, closeTo(-3.14, 1e-9));

      final lowerClamp = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
        <MixerKeyframeSample>[
          MixerKeyframeSample(
            localTime: doc.Q.of(0),
            valueDb: -95.0,
            interpolation: 'linear',
          ),
        ],
        deltaDb: -3.0,
      );
      expect(lowerClamp.hasNetChange, isTrue);
      expect(lowerClamp.clampedCount, 1);
      expect(lowerClamp.shifted[0].valueDb, -96.0);

      final saturated = AudioMixerKeyframesStrip.planBatchKeyframeOffset(
        <MixerKeyframeSample>[
          MixerKeyframeSample(
            localTime: doc.Q.of(0),
            valueDb: 12.0,
            interpolation: 'linear',
          ),
        ],
        deltaDb: 3.0,
      );
      expect(saturated.hasNetChange, isFalse);
    });

    testWidgets(
      'T2: batch unmute all & clear all solo are 1-step Undo/Redo and leave syncLock untouched',
      (tester) async {
        final session = _createSession(
          a1Muted: true,
          a2Muted: true,
          a1Solo: true,
          a2Solo: true,
        );
        final controller = session.professional;
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        // Unmute all audio tracks in 1 step
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.unmuteAllAudioKey),
        );
        expect(_trackOf(controller.nleDocument, _trackA1)['muted'], isFalse);
        expect(_trackOf(controller.nleDocument, _trackA2)['muted'], isFalse);
        expect(_trackOf(controller.nleDocument, _trackA1)['syncLock'], isFalse);

        // 1-step Undo restores both muted
        session.undo();
        await tester.pumpAndSettle();
        expect(_trackOf(controller.nleDocument, _trackA1)['muted'], isTrue);
        expect(_trackOf(controller.nleDocument, _trackA2)['muted'], isTrue);
        session.redo();
        await tester.pumpAndSettle();
        expect(_trackOf(controller.nleDocument, _trackA1)['muted'], isFalse);
        expect(_trackOf(controller.nleDocument, _trackA2)['muted'], isFalse);

        // Repeating unmute when none muted writes no undo entry
        final depthAfterUnmute = session.undoDepth;
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.unmuteAllAudioKey),
        );
        expect(session.undoDepth, depthAfterUnmute);

        // Clear all solo in 1 step
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.clearAllSoloKey),
        );
        expect(_trackOf(controller.nleDocument, _trackA1)['solo'], isFalse);
        expect(_trackOf(controller.nleDocument, _trackA2)['solo'], isFalse);
        session.undo();
        await tester.pumpAndSettle();
        expect(_trackOf(controller.nleDocument, _trackA1)['solo'], isTrue);
        expect(_trackOf(controller.nleDocument, _trackA2)['solo'], isTrue);
      },
    );

    testWidgets(
      'T3: batch keyframe +/-3.0 dB offset preserves shape & interpolation, clamps bounds, 1-step Undo/Redo',
      (tester) async {
        final session = _createSession(seedKeyframesOnClip1: true);
        final controller = session.professional;
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetPlus3DbKey),
        );
        var kfs = _gainKeyframesOf(controller.nleDocument, _clip1Id);
        expect(kfs.length, 3);
        expect(kfs[0]['value'], -9.0);
        expect(kfs[1]['value'], 3.0);
        expect(kfs[1]['interpolation'], 'hold');
        expect(kfs[2]['value'], 12.0);
        // Inline status explicitly informs user when keyframes hit boundary clamp.
        final bannerText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(AudioMixerKeyframesStrip.feedbackBannerKey),
            matching: find.byType(Text),
          ),
        );
        expect(bannerText.data, contains('1 枚已触及边界'));
        expect(bannerText.data, contains('钳制'));

        // 1-step Undo restores original values
        session.undo();
        await tester.pumpAndSettle();
        kfs = _gainKeyframesOf(controller.nleDocument, _clip1Id);
        expect(kfs[0]['value'], -12.0);
        expect(kfs[1]['value'], 0.0);
        expect(kfs[2]['value'], 11.0);

        // Offset -3.0 dB
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetMinus3DbKey),
        );
        kfs = _gainKeyframesOf(controller.nleDocument, _clip1Id);
        expect(kfs[0]['value'], -15.0);
        expect(kfs[1]['value'], -3.0);
        expect(kfs[2]['value'], 8.0);
      },
    );

    testWidgets(
      'T3b: -80 dB low gain and decimal precision round-trip without destructive rounding or -60 dB clamp',
      (tester) async {
        final session = _createSession();
        final controller = session.professional;
        addTearDown(session.dispose);

        controller.applyDocumentEditOperation(
          doc.CompoundEditOperation(
            <doc.EditOperation>[
              doc.SetGainKeyframe(_clip1Id, doc.Q.of(0), -80.0, interpolation: 'linear'),
              doc.SetGainKeyframe(_clip1Id, doc.Q.of(1), -6.25, interpolation: 'hold'),
              doc.SetGainKeyframe(_clip1Id, doc.Q.of(2), -3.14, interpolation: 'linear'),
            ],
            label: 'seed-low-precision-kf',
          ),
        );

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        // Tap -3 dB: -80 dB must become -83 dB (never raised to -60 dB), decimals preserved.
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetMinus3DbKey),
        );
        var kfs = _gainKeyframesOf(controller.nleDocument, _clip1Id);
        expect((kfs[0]['value'] as num).toDouble(), closeTo(-83.0, 1e-9));
        expect((kfs[1]['value'] as num).toDouble(), closeTo(-9.25, 1e-9));
        expect((kfs[2]['value'] as num).toDouble(), closeTo(-6.14, 1e-9));
        final bannerAfterMinus = tester.widget<Text>(
          find.descendant(
            of: find.byKey(AudioMixerKeyframesStrip.feedbackBannerKey),
            matching: find.byType(Text),
          ),
        );
        expect(bannerAfterMinus.data, isNot(contains('钳制')));

        // Undo then +3 dB -> -3 dB must round-trip losslessly.
        session.undo();
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetPlus3DbKey),
        );
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetMinus3DbKey),
        );
        kfs = _gainKeyframesOf(controller.nleDocument, _clip1Id);
        expect((kfs[0]['value'] as num).toDouble(), closeTo(-80.0, 1e-9));
        expect((kfs[1]['value'] as num).toDouble(), closeTo(-6.25, 1e-9));
        expect((kfs[2]['value'] as num).toDouble(), closeTo(-3.14, 1e-9));
      },
    );

    testWidgets(
      'T4: fail-closed on locked-only muted track, multi-select ambiguity, locked track/gain field & empty keyframes',
      (tester) async {
        final session = _createSession(
          includeLockedTrack: true,
          lockedTrackMuted: true,
          includeLockedGainClip: true,
        );
        final controller = session.professional;
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapStrip(controller));
        await tester.pumpAndSettle();

        final initialUndo = session.undoDepth;

        // 1. Only locked audio track is muted -> FIELD_LOCKED
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.unmuteAllAudioKey),
        );
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(session.undoDepth, initialUndo);

        // 2. No keyframes on clip 1 -> inline hint, zero undo
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetPlus3DbKey),
        );
        expect(session.undoDepth, initialUndo);

        // 3. Multi-select audio clips -> AMBIGUOUS_AUDIO_SELECTION
        session.selectClip(_clip1Id);
        session.selectClip(_clip2Id, additive: true);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetPlus3DbKey),
        );
        expect(find.textContaining('AMBIGUOUS_AUDIO_SELECTION'), findsWidgets);
        expect(session.undoDepth, initialUndo);

        // 4. Clip with lockedFields: ['gain'] -> FIELD_LOCKED
        session.selectClip(_clipLockedGainId);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetPlus3DbKey),
        );
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(session.undoDepth, initialUndo);

        // 5. Clip on locked audio track -> FIELD_LOCKED
        session.selectClip(_clipLockedTrackId);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(AudioMixerKeyframesStrip.batchOffsetMinus3DbKey),
        );
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(session.undoDepth, initialUndo);
      },
    );

    testWidgets(
      'T5: 3-viewport zero overflow, >=48dp targets, semantics & static Web-safe redlines',
      (tester) async {
        final session = _createSession(a1Muted: true, seedKeyframesOnClip1: true);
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
            AudioMixerKeyframesStrip.unmuteAllAudioKey,
            AudioMixerKeyframesStrip.clearAllSoloKey,
            AudioMixerKeyframesStrip.batchOffsetMinus3DbKey,
            AudioMixerKeyframesStrip.batchOffsetPlus3DbKey,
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
            find.byKey(AudioMixerKeyframesStrip.unmuteAllAudioKey),
          );
          expect(node.flagsCollection.isButton, isTrue);
          expect(node.flagsCollection.isEnabled, Tristate.isTrue);
        } finally {
          handle.dispose();
        }

        final src = File('lib/audio_mixer_keyframes_strip.dart')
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
