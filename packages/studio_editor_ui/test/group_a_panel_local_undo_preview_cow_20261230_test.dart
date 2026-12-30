import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Persisted timeline content, ignoring playhead, snapping and selection.
String timeline(DesktopWorkbenchSession s) {
  final j = jsonDecode(jsonEncode(s.toProjectJson())) as Map<String, dynamic>;
  j.remove('playheadUs');
  j.remove('snapping');
  void stripSelection(dynamic node) {
    if (node is Map) {
      node.remove('selected');
      node.values.forEach(stripSelection);
    } else if (node is List) {
      node.forEach(stripSelection);
    }
  }

  stripSelection(j);
  return jsonEncode(j);
}

Object? clipField(DesktopWorkbenchSession s, String clipId, String key) {
  final clips = s.professionalPanelPreview['clips'];
  if (clips is! Map) return null;
  final clip = clips[clipId];
  if (clip is! Map) return null;
  return clip[key];
}

Object? mixerField(DesktopWorkbenchSession s, String track, String key) {
  final mixer = s.professionalPanelPreview['mixer'];
  if (mixer is! Map) return null;
  final row = mixer[track];
  if (row is! Map) return null;
  return row[key];
}

DesktopWorkbenchSession sessionWithCaption() {
  final session = DesktopWorkbenchSession();
  final baseClip = session.clips.first;
  final vTrackId = baseClip.trackId;
  const hostStartUs = 1000000;
  final clips = <WorkbenchClip>[
    WorkbenchClip(
      id: 'clip-lead',
      label: 'clip-lead',
      trackId: vTrackId,
      startUs: 0,
      durationUs: hostStartUs,
      selected: false,
    ),
    WorkbenchClip(
      id: 'clip-1',
      label: 'clip-1',
      trackId: vTrackId,
      startUs: hostStartUs,
      durationUs: 3000000,
      selected: true,
    ),
  ];
  final tracks = <WorkbenchTrack>[
    ...session.tracks.where((t) => t.id == vTrackId),
    const WorkbenchTrack(id: 'c-track-1'),
  ];
  session.commitProfessional(
    {
      ...session.professional.data,
      'trackKinds': {vTrackId: 'video', 'c-track-1': 'caption'},
    },
    clips: clips,
    tracks: tracks,
    message: 'seed-clips',
  );

  final raw = Map<String, dynamic>.from(
    session.professional.nleDocument.toJson(),
  );
  for (final t in ((raw['sequences'] as List).first['tracks'] as List)) {
    if (t is Map && t['id'] == 'c-track-1') {
      t['kind'] = 'caption';
      t['busId'] = null;
    }
  }
  final hostStart = doc.Q.of(1);
  final captionStart = doc.Q(BigInt.from(3), BigInt.from(2));
  final captionDuration = doc.Q.of(2);
  raw['captions'] = [
    {
      'id': 'cap-1',
      'version': '1',
      'trackId': 'c-track-1',
      'text': 'Hello World',
      'language': 'en',
      'speakerId': null,
      'styleEffectId': null,
      'timelineRange': {
        'start': captionStart.toJson(),
        'duration': captionDuration.toJson(),
      },
      'anchor': {
        'kind': 'clipLocal',
        'clipId': 'clip-1',
        'range': {
          'start': (captionStart - hostStart).toJson(),
          'duration': captionDuration.toJson(),
        },
      },
      'words': <dynamic>[],
      'manualFields': <dynamic>[],
    },
  ];
  final validated = doc.ProjectDocument.fromJson(raw);
  session.commitProfessional(
    {
      ...session.professional.data,
      'nleDocument': validated.toJson(),
      'trackKinds': {vTrackId: 'video', 'c-track-1': 'caption'},
    },
    clips: clips,
    tracks: tracks,
    message: 'seed-caption',
  );
  session.selectClip('clip-1');
  return session;
}

audio.AudioBuffer beatPcm() {
  return audio.AudioBuffer(
    sampleRate: 48000,
    planes: [
      [
        for (var i = 0; i < 48000 * 2; i++)
          math.sin(2 * math.pi * 2 * i / 48000) * (i % 12000 < 400 ? 1 : 0.05),
      ],
    ],
  );
}

void expectOneUndoRoundtrip(
  DesktopWorkbenchSession s,
  String name,
  void Function() run,
) {
  final before = timeline(s);
  final depth = s.undoDepth;
  run();
  final after = timeline(s);
  expect(after, isNot(equals(before)), reason: '$name must change timeline');
  expect(s.undoDepth, depth + 1, reason: '$name must be exactly 1 undo step');
  s.undo();
  expect(timeline(s), equals(before), reason: '$name undo restores exactly');
  expect(s.canRedo, isTrue, reason: '$name undo leaves redo available');
  s.redo();
  expect(timeline(s), equals(after), reason: '$name redo reapplies exactly');
}

void main() {
  group('Group A panel preview copy-on-write panelLocalUndo', () {
    test('T1 set inside active panel session supports local undo/redo, Apply and Cancel', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.selectClip('clip-v1');
      final c = s.professional;
      final prePanel = timeline(s);
      final depth = s.undoDepth;

      s.beginPanelSession(label: '遮罩');
      final liveBefore = s.professionalPanelPreview;
      final clipsBefore = liveBefore['clips'];
      final maskBefore = clipField(s, 'clip-v1', 'mask');

      c.set('mask', 'circle');
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      expect(
        identical(liveBefore, s.professionalPanelPreview),
        isFalse,
        reason: 'preview must publish a new top-level map',
      );
      expect(
        identical(liveBefore['clips'], clipsBefore),
        isTrue,
        reason: 'original live map must not be rewritten in place',
      );
      if (clipsBefore is Map) {
        final oldClip = clipsBefore['clip-v1'];
        expect(oldClip is Map ? oldClip['mask'] : null, maskBefore);
      }
      expect(s.undoDepth, depth, reason: 'panel preview must not touch global undo');

      s.panelLocalUndo();
      expect(clipField(s, 'clip-v1', 'mask'), maskBefore);
      s.panelLocalRedo();
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');

      expect(s.applyPanelSession(), isTrue);
      expect(s.hasActivePanelSession, isFalse);
      expect(s.undoDepth, depth + 1, reason: 'Apply merges panel edits into 1 undo step');
      final applied = timeline(s);
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      s.undo();
      expect(timeline(s), prePanel);
      s.redo();
      expect(timeline(s), applied);

      final cancelBase = timeline(s);
      final cancelDepth = s.undoDepth;
      s.beginPanelSession(label: '遮罩取消');
      c.set('mask', 'rect');
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      s.panelLocalUndo();
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      c.set('mask', 'rect');
      s.cancelPanelSession();
      expect(timeline(s), cancelBase);
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      expect(s.undoDepth, cancelDepth);
    });

    test('T2 setMany inside active panel session undoes and redoes both keys together', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.selectClip('clip-v1');
      final c = s.professional;
      final prePanel = timeline(s);
      final depth = s.undoDepth;

      s.beginPanelSession(label: '多键');
      final liveBefore = s.professionalPanelPreview;
      final clipsBefore = liveBefore['clips'];
      final maskBefore = clipField(s, 'clip-v1', 'mask');
      final opacityBefore = clipField(s, 'clip-v1', 'opacity');

      c.setMany({'mask': 'rect', 'opacity': 0.5});
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      expect(clipField(s, 'clip-v1', 'opacity'), 0.5);
      expect(identical(liveBefore, s.professionalPanelPreview), isFalse);
      expect(identical(liveBefore['clips'], clipsBefore), isTrue);

      s.panelLocalUndo();
      expect(clipField(s, 'clip-v1', 'mask'), maskBefore);
      expect(clipField(s, 'clip-v1', 'opacity'), opacityBefore);
      s.panelLocalRedo();
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      expect(clipField(s, 'clip-v1', 'opacity'), 0.5);

      expect(s.applyPanelSession(), isTrue);
      expect(s.undoDepth, depth + 1);
      s.undo();
      expect(timeline(s), prePanel);
      expect(clipField(s, 'clip-v1', 'mask'), maskBefore);
      expect(clipField(s, 'clip-v1', 'opacity'), opacityBefore);

      final cancelBase = timeline(s);
      final cancelDepth = s.undoDepth;
      s.beginPanelSession(label: '多键取消');
      c.setMany({'mask': 'circle', 'opacity': 0.25});
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      expect(clipField(s, 'clip-v1', 'opacity'), 0.25);
      s.cancelPanelSession();
      expect(timeline(s), cancelBase);
      expect(s.undoDepth, cancelDepth);
    });

    test('T3 setMixer inside active panel session supports local undo/redo, Apply and Cancel', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final prePanel = timeline(s);
      final depth = s.undoDepth;

      s.beginPanelSession(label: '混音');
      final liveBefore = s.professionalPanelPreview;
      final mixerBefore = liveBefore['mixer'];
      final panBefore = mixerField(s, 'A1', 'pan');

      c.setMixer('A1', 'pan', 0.4);
      expect(mixerField(s, 'A1', 'pan'), 0.4);
      expect(identical(liveBefore, s.professionalPanelPreview), isFalse);
      expect(
        identical(liveBefore['mixer'], mixerBefore),
        isTrue,
        reason: 'original live mixer must not be rewritten in place',
      );

      s.panelLocalUndo();
      expect(mixerField(s, 'A1', 'pan'), panBefore);
      s.panelLocalRedo();
      expect(mixerField(s, 'A1', 'pan'), 0.4);

      expect(s.applyPanelSession(), isTrue);
      expect(s.undoDepth, depth + 1);
      final applied = timeline(s);
      s.undo();
      expect(timeline(s), prePanel);
      s.redo();
      expect(timeline(s), applied);

      final cancelBase = timeline(s);
      final cancelDepth = s.undoDepth;
      s.beginPanelSession(label: '混音取消');
      c.setMixer('A1', 'pan', -0.2);
      expect(mixerField(s, 'A1', 'pan'), -0.2);
      s.cancelPanelSession();
      expect(timeline(s), cancelBase);
      expect(mixerField(s, 'A1', 'pan'), 0.4);
      expect(s.undoDepth, cancelDepth);
    });

    test('T4 mixed set, setMany and setMixer step back and forward inside one panel session', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.selectClip('clip-v1');
      final c = s.professional;
      final prePanel = timeline(s);
      final depth = s.undoDepth;

      s.beginPanelSession(label: '混合');
      final s0 = timeline(s);
      final mask0 = clipField(s, 'clip-v1', 'mask');
      final opacity0 = clipField(s, 'clip-v1', 'opacity');
      final pan0 = mixerField(s, 'A1', 'pan');

      c.set('mask', 'circle');
      final s1 = timeline(s);
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');

      c.setMany({'mask': 'rect', 'opacity': 0.5});
      final s2 = timeline(s);
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      expect(clipField(s, 'clip-v1', 'opacity'), 0.5);

      c.setMixer('A1', 'pan', 0.4);
      final s3 = timeline(s);
      expect(mixerField(s, 'A1', 'pan'), 0.4);
      expect(s.undoDepth, depth);

      s.panelLocalUndo();
      expect(timeline(s), s2);
      expect(mixerField(s, 'A1', 'pan'), pan0);
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      s.panelLocalUndo();
      expect(timeline(s), s1);
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      expect(clipField(s, 'clip-v1', 'opacity'), opacity0);
      s.panelLocalUndo();
      expect(timeline(s), s0);
      expect(clipField(s, 'clip-v1', 'mask'), mask0);

      s.panelLocalRedo();
      expect(timeline(s), s1);
      expect(clipField(s, 'clip-v1', 'mask'), 'circle');
      s.panelLocalRedo();
      expect(timeline(s), s2);
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      expect(clipField(s, 'clip-v1', 'opacity'), 0.5);
      s.panelLocalRedo();
      expect(timeline(s), s3);
      expect(mixerField(s, 'A1', 'pan'), 0.4);

      expect(s.applyPanelSession(), isTrue);
      expect(s.undoDepth, depth + 1, reason: 'Apply merges all 3 edits into 1 undo step');
      expect(timeline(s), s3);
      s.undo();
      expect(timeline(s), prePanel);
      s.redo();
      expect(timeline(s), s3);
    });
  });

  group('Group A T5 audited u3 write sites undo/redo roundtrip', () {
    test('professional_keymaps binding edit is one undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      expectOneUndoRoundtrip(s, 'keymap binding', () {
        final r = setProfessionalKeyBinding(
          c,
          DesktopInteractionPlatform.linux,
          actionId: 'splitEdit',
          key: 'B',
          modifiers: {KeyModifier.primary},
          replace: true,
        );
        expect(r.ok, isTrue, reason: r.error);
      });
      expect(c.data['keymapOverrides'], isNotNull);
    });

    test('setMany outside a panel session is one undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.selectClip('clip-v1');
      final c = s.professional;
      expect(s.hasActivePanelSession, isFalse);
      expectOneUndoRoundtrip(s, 'setMany outside panel', () {
        c.setMany({'mask': 'rect', 'opacity': 0.5});
      });
      expect(clipField(s, 'clip-v1', 'mask'), 'rect');
      expect(clipField(s, 'clip-v1', 'opacity'), 0.5);
    });

    test('confirmBeatCandidates is one undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.selectClip('clip-a1');
      final c = s.professional;
      c.pcmLoader = (source) async => null;
      c.pcm['clip-a1'] = beatPcm();
      c.proposeBeatCandidates();
      expect(c.beatCandidates, isNotEmpty);
      expect(s.markers, isEmpty);
      expectOneUndoRoundtrip(s, 'confirmBeatCandidates', () {
        c.confirmBeatCandidates();
      });
    });

    test('setMixerTwoPassEnabled is one undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      expect(c.mixerTwoPassEnabled, isFalse);
      expectOneUndoRoundtrip(s, 'setMixerTwoPassEnabled', () {
        c.setMixerTwoPassEnabled(true);
      });
      expect(c.data['mixerTwoPass'], isA<Map>());
      expect((c.data['mixerTwoPass'] as Map)['enabled'], isTrue);
    });

    test('setMixerTwoPassTarget is one undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      expectOneUndoRoundtrip(s, 'setMixerTwoPassTarget', () {
        c.setMixerTwoPassTarget(-23);
      });
      expect((c.data['mixerTwoPass'] as Map)['targetLufs'], -23);
    });

    test('syncDynamicCaptionToTimeline is one undo step', () {
      final s = sessionWithCaption();
      addTearDown(s.dispose);
      final c = s.professional;
      c.set('captionStyle', 'bounce');
      c.set('asrWords', [
        {'text': 'Hello', 'startMs': 400, 'endMs': 900, 'manualEdited': false},
        {'text': 'World', 'startMs': 900, 'endMs': 1600, 'manualEdited': true},
      ]);
      expectOneUndoRoundtrip(s, 'syncDynamicCaptionToTimeline', () {
        final res = c.syncDynamicCaptionToTimeline();
        expect(res.ok, isTrue, reason: res.message);
      });
    });

    test('confirmMulticamFlatten is one undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      s.selectClip('clip-v1');
      s.selectClip('clip-v2', additive: true);
      c.pcm['clip-v1'] = beatPcm();
      c.pcm['clip-v2'] = beatPcm();
      c.runMulticamSync();
      c.flattenMulticamToTimeline();
      expect(
        c.multicamFlattenAwaitingConfirm,
        isTrue,
        reason: c.multicamNote,
      );
      expectOneUndoRoundtrip(s, 'confirmMulticamFlatten', () {
        c.confirmMulticamFlatten();
      });
    });
  });
}
