import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_audio_gain_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _buildDocument({
  bool twoAudioClips = true,
  bool lockAudioTrack = false,
  bool manualGainLockedOnSecond = false,
}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final streams = (asset['streams'] as List).cast<Map<String, dynamic>>();
  const audioStreamId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-1';
  streams.add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '8'},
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

  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': 30, 'd': 1};
  seq['duration'] = {'n': '6', 'd': 1};
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final videoTemplate =
      jsonDecode(jsonEncode((videoTrack['items'] as List).first))
          as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  videoTrack['items'] = [videoTemplate];

  final audioTrack =
      jsonDecode(jsonEncode(videoTrack)) as Map<String, dynamic>;
  audioTrack['id'] = 'track-a1';
  audioTrack['kind'] = 'audio';
  audioTrack['name'] = 'A1';
  audioTrack['order'] = tracks.length;
  audioTrack['busId'] = 'bus-master';
  audioTrack['locked'] = lockAudioTrack;

  Map<String, dynamic> makeAudioClip(
    String id,
    int startSec,
    int durationSec, {
    bool manualGainLocked = false,
  }) {
    final c = jsonDecode(jsonEncode(videoTemplate)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = 'track-a1';
    c['timelineRange'] = {
      'start': {'n': '$startSec', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    c['sourceRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': '$durationSec', 'd': 1},
    };
    (c['source'] as Map<String, dynamic>)['streamId'] = audioStreamId;
    if (manualGainLocked) {
      c['lockedFields'] = <String>['gain'];
    } else {
      c.remove('officialManualGainLocked');
    }
    return c;
  }

  audioTrack['items'] = twoAudioClips
      ? [
          makeAudioClip('clip-a1', 0, 2),
          makeAudioClip(
            'clip-a2',
            2,
            4,
            manualGainLocked: manualGainLockedOnSecond,
          ),
        ]
      : [makeAudioClip('clip-a1', 0, 4)];
  tracks.add(audioTrack);
  return doc.ProjectDocument.fromJson(raw);
}

List<Map<String, dynamic>> _gainKeyframesOf(
  doc.ProjectDocument document,
  String clipId,
) {
  final raw = document.toJson();
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  Map<String, dynamic>? clip;
  for (final t in tracks) {
    for (final item in (t['items'] as List).cast<Map<String, dynamic>>()) {
      if (item['id'] == clipId) clip = item;
    }
  }
  if (clip == null) return const [];
  final effectIds = (clip['effectIds'] as List?) ?? const [];
  final effects = (raw['effects'] as List?)?.cast<Map<String, dynamic>>() ??
      const <Map<String, dynamic>>[];
  final out = <Map<String, dynamic>>[];
  for (final id in effectIds) {
    for (final e in effects) {
      if (e['id'] == id && e['type'] == 'gain') {
        for (final kf in (e['keyframes'] as List?) ?? const []) {
          out.add(Map<String, dynamic>.from(kf as Map));
        }
      }
    }
  }
  return out;
}

doc.ProjectDocument _seedKeyframes(
  doc.ProjectDocument base,
  String clipId,
  List<(doc.Q, double, String)> items,
) {
  final tmp = DesktopWorkbenchSession();
  tmp.professional.bindNleDocument(base);
  for (var i = 0; i < items.length; i++) {
    final (q, db, interp) = items[i];
    final res = tmp.professional.applyDocumentEditOperation(
      doc.SetGainKeyframe(clipId, q, db, interpolation: interp),
      okMessage: 'seed-$i',
      idPrefix: 'seed-a35',
    );
    expect(res.ok, isTrue, reason: 'seed keyframe $i failed: ${res.message}');
  }
  return tmp.professional.nleDocument;
}

DesktopWorkbenchSession _newSession(doc.ProjectDocument document) {
  final session = DesktopWorkbenchSession();
  session.commitProfessional(
    const {},
    clips: const [
      WorkbenchClip(
        id: 'clip-a1',
        label: 'A1-1',
        trackId: 'track-a1',
        startUs: 0,
        durationUs: 2000000,
      ),
      WorkbenchClip(
        id: 'clip-a2',
        label: 'A1-2',
        trackId: 'track-a1',
        startUs: 2000000,
        durationUs: 4000000,
      ),
    ],
  );
  session.professional.bindNleDocument(document);
  return session;
}

Widget _wrapHarness(
  DesktopWorkbenchSession session, {
  Size size = const Size(1280, 800),
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: InspectorAudioGainKeyframeControls(
              controller: session.professional,
            ),
          ),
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
  group('Slice A35: InspectorAudioGainKeyframeControls nav & atomic clear', () {
    testWidgets(
      'T1: prev/next jumps playhead via scrubTo using startQ, pauses playback, '
      'handles sub-video-frame 48kHz keyframe without skip/loop, and updates/removes exact sub-frame keyframe',
      (tester) async {
        // clip-a2 starts at startQ = 2s (after clip-a1 duration 2s) under 30fps.
        // 24480/48000 = 0.51s is strictly between 30fps frame 15 (0.50s) and frame 16 (0.5333s).
        final subFrameQ = doc.Q(BigInt.from(24480), BigInt.from(48000));
        final seeded = _seedKeyframes(
          _buildDocument(twoAudioClips: true),
          'clip-a2',
          [
            (doc.Q.of(0), 0.0, 'linear'),
            (subFrameQ, -12.0, 'hold'),
            (doc.Q(BigInt.from(2), BigInt.from(1)), -6.0, 'linear'),
          ],
        );

        final session = _newSession(seeded);
        session.selectClip('clip-a2');
        // Place playhead before clip-a2 (1.0s) and simulate active playback.
        session.scrubTo(1000000);
        session.isPlaying = true;

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_wrapHarness(session));
          await tester.pumpAndSettle();

          // Before clip-a2: prev disabled, next enabled, badge liveRegion not matched.
          final prevSem0 = tester.getSemantics(
            find.byKey(InspectorAudioGainKeyframeControls.prevKeyframeKey),
          );
          final nextSem0 = tester.getSemantics(
            find.byKey(InspectorAudioGainKeyframeControls.nextKeyframeKey),
          );
          expect(prevSem0.flagsCollection.isEnabled, Tristate.isFalse);
          expect(nextSem0.flagsCollection.isEnabled, Tristate.isTrue);

          final badgeFinder = find.byKey(
            InspectorAudioGainKeyframeControls.keyframePositionBadgeKey,
          );
          expect(badgeFinder, findsOneWidget);
          expect(
            tester.getSemantics(badgeFinder).flagsCollection.isLiveRegion,
            isTrue,
          );

          // Jump 1: next -> keyframe #1 at clip-a2 startQ (2.0s = 2_000_000us), pauses playback.
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.nextKeyframeKey),
          );
          expect(session.isPlaying, isFalse);
          expect(session.playheadUs, 2000000);
          expect(find.textContaining('第 1/3 个关键帧'), findsOneWidget);

          // Jump 2: next -> sub-video-frame keyframe #2 at 2.0s + 0.51s = 2_510_000us!
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.nextKeyframeKey),
          );
          expect(session.playheadUs, 2510000);
          expect(find.textContaining('第 2/3 个关键帧'), findsOneWidget);
          // Backfilled hold interpolation active.
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorAudioGainKeyframeControls.interpHoldKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );

          // Jump 3: next -> keyframe #3 at 2.0s + 2.0s = 4_000_000us, next now disabled.
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.nextKeyframeKey),
          );
          expect(session.playheadUs, 4000000);
          expect(find.textContaining('第 3/3 个关键帧'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    InspectorAudioGainKeyframeControls.nextKeyframeKey,
                  ),
                )
                .flagsCollection
                .isEnabled,
            Tristate.isFalse,
          );

          // Jump back: prev -> lands back on exact sub-video-frame keyframe #2 (2_510_000us).
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.prevKeyframeKey),
          );
          expect(session.playheadUs, 2510000);
          expect(find.textContaining('第 2/3 个关键帧'), findsOneWidget);

          // Post-jump UPDATE on sub-video-frame keyframe: change to -6 dB & click addButtonKey.
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.presetNeg6Key),
          );
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.addButtonKey),
          );
          final afterUpdate = _gainKeyframesOf(
            session.professional.nleDocument,
            'clip-a2',
          );
          expect(
            afterUpdate.length,
            3,
            reason:
                'must update existing sub-frame keyframe, not create a 4th one',
          );
          final updatedSub = afterUpdate.firstWhere(
            (kf) =>
                doc.Q.fromJson(Map<String, dynamic>.from(kf['localTime'] as Map)) ==
                subFrameQ,
          );
          expect((updatedSub['value'] as num).toDouble(), closeTo(-6.0, 0.01));

          // Post-jump REMOVE on sub-video-frame keyframe: removes exact 24480/48000 keyframe.
          await _tapVisible(
            tester,
            find.byKey(InspectorAudioGainKeyframeControls.removeButtonKey),
          );
          final afterRemove = _gainKeyframesOf(
            session.professional.nleDocument,
            'clip-a2',
          );
          expect(afterRemove.length, 2);
          expect(
            afterRemove.any(
              (kf) =>
                  doc.Q.fromJson(
                    Map<String, dynamic>.from(kf['localTime'] as Map),
                  ) ==
                  subFrameQ,
            ),
            isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: clearAllKeyframesKey requires explicit single clip selection (disabled on fallback-to-first) '
      'and clears all keyframes in one CompoundEditOperation reversible with single Undo/Redo',
      (tester) async {
        final seeded = _seedKeyframes(
          _buildDocument(twoAudioClips: true),
          'clip-a1',
          [
            (doc.Q.of(0), 0.0, 'linear'),
            (doc.Q.of(1), -12.0, 'hold'),
          ],
        );
        final session = _newSession(seeded);
        // No clip selected -> fallback-to-first (clip-a1).
        session.clearSelection();
        session.scrubTo(500000);

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_wrapHarness(session));
          await tester.pumpAndSettle();

          final clearFinder = find.byKey(
            InspectorAudioGainKeyframeControls.clearAllKeyframesKey,
          );
          expect(clearFinder, findsOneWidget);
          expect(
            tester.getSemantics(clearFinder).flagsCollection.isEnabled,
            Tristate.isFalse,
            reason:
                'clearAll must stay disabled when no audio clip is explicitly selected',
          );
          final undoDepthBefore = session.undoDepth;
          expect(
            _gainKeyframesOf(session.professional.nleDocument, 'clip-a1').length,
            2,
          );

          // Explicitly select clip-a1 -> clearAll becomes enabled.
          session.selectClip('clip-a1');
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(clearFinder).flagsCollection.isEnabled,
            Tristate.isTrue,
          );

          await _tapVisible(tester, clearFinder);
          expect(
            _gainKeyframesOf(session.professional.nleDocument, 'clip-a1'),
            isEmpty,
          );
          expect(session.undoDepth, undoDepthBefore + 1);
          // Now 0 keyframes -> clearAll disabled.
          expect(
            tester.getSemantics(clearFinder).flagsCollection.isEnabled,
            Tristate.isFalse,
          );

          // Single Undo restores all 2 keyframes atomically!
          session.undo();
          await tester.pumpAndSettle();
          expect(
            _gainKeyframesOf(session.professional.nleDocument, 'clip-a1').length,
            2,
          );

          // Single Redo clears all 2 keyframes again!
          session.redo();
          await tester.pumpAndSettle();
          expect(
            _gainKeyframesOf(session.professional.nleDocument, 'clip-a1'),
            isEmpty,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: locked audio track, manually locked gain field, and multi-selection ambiguity fail closed '
      'without mutating document or pushing undo history',
      (tester) async {
        // Case A: Audio track locked == true.
        final baseUnlocked = _seedKeyframes(
          _buildDocument(twoAudioClips: true),
          'clip-a1',
          [
            (doc.Q.of(0), 0.0, 'linear'),
            (doc.Q.of(1), -6.0, 'linear'),
          ],
        );
        final lockedTrackRaw = baseUnlocked.toJson();
        final lockedTracks = ((lockedTrackRaw['sequences'] as List).first
            as Map)['tracks'] as List;
        for (final t in lockedTracks) {
          if ((t as Map)['kind'] == 'audio') t['locked'] = true;
        }
        final lockedTrackDoc = doc.ProjectDocument.fromJson(lockedTrackRaw);
        final sessionLockedTrack = _newSession(lockedTrackDoc);
        sessionLockedTrack.selectClip('clip-a1');

        final lockedTrackUndoBefore = sessionLockedTrack.undoDepth;
        await tester.pumpWidget(_wrapHarness(sessionLockedTrack));
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.clearAllKeyframesKey),
        );
        expect(
          _gainKeyframesOf(
            sessionLockedTrack.professional.nleDocument,
            'clip-a1',
          ).length,
          2,
        );
        expect(sessionLockedTrack.undoDepth, lockedTrackUndoBefore);

        // Case B: Clip officialManualGainLocked == true.
        final manualLockedRaw = _seedKeyframes(
          _buildDocument(twoAudioClips: true),
          'clip-a2',
          [
            (doc.Q.of(0), 0.0, 'linear'),
            (doc.Q.of(1), -12.0, 'hold'),
          ],
        ).toJson();
        final mTracks = ((manualLockedRaw['sequences'] as List).first
            as Map)['tracks'] as List;
        for (final t in mTracks) {
          if ((t as Map)['kind'] == 'audio') {
            for (final item in (t['items'] as List)) {
              if ((item as Map)['id'] == 'clip-a2') {
                item['lockedFields'] = <String>['gain'];
              }
            }
          }
        }
        final manualLockedDoc = doc.ProjectDocument.fromJson(manualLockedRaw);
        final sessionManual = _newSession(manualLockedDoc);
        sessionManual.selectClip('clip-a2');

        final manualUndoBefore = sessionManual.undoDepth;
        await tester.pumpWidget(_wrapHarness(sessionManual));
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          find.byKey(InspectorAudioGainKeyframeControls.clearAllKeyframesKey),
        );
        expect(
          _gainKeyframesOf(
            sessionManual.professional.nleDocument,
            'clip-a2',
          ).length,
          2,
        );
        expect(sessionManual.undoDepth, manualUndoBefore);

        // Case C: Multi-selection ambiguity disables all 3 new buttons and does not move playhead.
        final sessionAmbig = _newSession(baseUnlocked);
        sessionAmbig.selectClip('clip-a1');
        sessionAmbig.selectClip('clip-a2', additive: true);
        sessionAmbig.scrubTo(750000);
        final ambigUndoBefore = sessionAmbig.undoDepth;

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_wrapHarness(sessionAmbig));
          await tester.pumpAndSettle();
          for (final key in const <Key>[
            InspectorAudioGainKeyframeControls.prevKeyframeKey,
            InspectorAudioGainKeyframeControls.nextKeyframeKey,
            InspectorAudioGainKeyframeControls.clearAllKeyframesKey,
          ]) {
            expect(
              tester.getSemantics(find.byKey(key)).flagsCollection.isEnabled,
              Tristate.isFalse,
            );
          }
          expect(sessionAmbig.playheadUs, 750000);
          expect(sessionAmbig.undoDepth, ambigUndoBefore);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, >=48x48dp targets, zero dialogs',
      (tester) async {
        final seeded = _seedKeyframes(
          _buildDocument(twoAudioClips: true),
          'clip-a1',
          [(doc.Q.of(0), 0.0, 'linear'), (doc.Q.of(1), -6.0, 'linear')],
        );
        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          final session = _newSession(seeded);
          session.selectClip('clip-a1');
          session.scrubTo(500000);

          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrapHarness(session, size: size));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);

          for (final key in const <Key>[
            InspectorAudioGainKeyframeControls.prevKeyframeKey,
            InspectorAudioGainKeyframeControls.nextKeyframeKey,
            InspectorAudioGainKeyframeControls.clearAllKeyframesKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('T5: static Web-safe, redline, and honesty lock guard', () {
      final src = File('lib/inspector_audio_gain_keyframe_controls.dart')
          .readAsStringSync();
      for (final forbidden in const <String>[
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
        expect(src.contains(forbidden), isFalse, reason: 'forbidden: $forbidden');
      }
      expect(
        InspectorAudioGainKeyframeControls.permanentHonestyLocks,
        containsAll(const <String>[
          'audioSampleGrid48kHz=true',
          'trackMuteSoloUntouched=true',
          'syncModeUntouched=true',
          'i023Closed=false',
          'defaultExportUsesLimiter=false',
          'verifiedOnCloudLinuxOnly=true',
        ]),
      );
    });
  });
}
