import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

DesktopWorkbenchSession _sessionWithCaption({
  required doc.Q hostStart,
  required doc.Q captionStart,
  required doc.Q captionDuration,
  String anchorKind = 'clipLocal',
  bool captionTrackLocked = false,
  bool captionTrackMuted = false,
  List<String> manualFields = const [],
  Map<String, dynamic>? extraExtensions,
}) {
  final session = DesktopWorkbenchSession();
  final baseClip = session.clips.first;
  final vTrackId = baseClip.trackId;
  final hostStartUs = (hostStart.n * BigInt.from(1000000) ~/ hostStart.d).toInt();
  final clips = <WorkbenchClip>[
    if (hostStartUs > 0)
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
    WorkbenchTrack(
      id: 'c-track-1',
      locked: captionTrackLocked,
      muted: captionTrackMuted,
      solo: false,
    ),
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
  final Map<String, dynamic> anchor;
  if (anchorKind == 'clipLocal') {
    anchor = {
      'kind': 'clipLocal',
      'clipId': 'clip-1',
      'range': {
        'start': (captionStart - hostStart).toJson(),
        'duration': captionDuration.toJson(),
      },
    };
  } else if (anchorKind == 'source') {
    anchor = {
      'kind': 'source',
      'clipId': 'clip-1',
      'range': {
        'start': (captionStart - hostStart).toJson(),
        'duration': captionDuration.toJson(),
      },
    };
  } else {
    anchor = {'kind': 'absolute', 'clipId': null, 'range': null};
  }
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
      'anchor': anchor,
      'words': <dynamic>[],
      'manualFields': manualFields,
    },
  ];
  if (extraExtensions != null) {
    final ext = Map<String, dynamic>.from((raw['extensions'] as Map?) ?? const {});
    ext.addAll(extraExtensions);
    raw['extensions'] = ext;
  }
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
  return session;
}

void main() {
  group('T3 (UI): dynamic caption page sync, WordTimedCaption.startMs=0, and timeline preview', () {
    test('syncs clipLocal/source captions undoably, converts clip-local ms to caption-local ms, preserves manualEdited & manualFields', () {
      // Host clip starts at 1s; caption starts at 1.5s (offset = 500ms) for 2s (2000ms).
      final session = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q(BigInt.from(3), BigInt.from(2)),
        captionDuration: doc.Q.of(2),
        anchorKind: 'clipLocal',
        manualFields: const ['text', 'timing'],
      );
      addTearDown(session.dispose);
      final ctrl = session.professional;

      // Configure clip-local asrWords:
      // Word 0 [0, 300) is before caption [500, 2500) -> discarded.
      // Word 1 [400, 900) crosses caption start 500 -> clamped to [0, 400).
      // Word 2 [900, 1600) -> [400, 1100) with manualEdited: true.
      // Word 3 [2300, 2700) crosses caption end 2500 -> clamped to [1800, 2000).
      ctrl.set('captionStyle', 'bounce');
      ctrl.set('asrWords', [
        {'text': 'pre', 'startMs': 0, 'endMs': 300, 'manualEdited': false},
        {'text': 'Hello', 'startMs': 400, 'endMs': 900, 'manualEdited': false},
        {'text': 'World', 'startMs': 900, 'endMs': 1600, 'manualEdited': true},
        {'text': 'tail', 'startMs': 2300, 'endMs': 2700, 'manualEdited': false},
      ]);

      // Before sync: preview reports unsynced.
      session.playheadUs = 2000000; // 2.0s => clip-local 1000ms => caption-local 500ms
      final pre = ctrl.evaluateDynamicCaptionPagePreview();
      expect(pre.hasTargetCaptions, isTrue);
      expect(pre.synced, isFalse);

      // Sync to timeline (undoable).
      final res = ctrl.syncDynamicCaptionToTimeline();
      expect(res.ok, isTrue);

      final afterJson = ctrl.nleDocument.toJson();
      final cap0 = (afterJson['captions'] as List).first as Map;
      expect(cap0['text'], 'Hello World');
      expect(cap0['words'], isEmpty);
      expect(cap0['manualFields'], ['text', 'timing']);
      expect(() => doc.ProjectDocument.fromJson(afterJson), returnsNormally);

      // Clip asrWords manualEdited preserved!
      final asrAfter = ctrl.config['asrWords'] as List;
      expect((asrAfter[2] as Map)['manualEdited'], isTrue);

      // Motion & words written into extensions.
      final motion = doc.readProjectCaptionMotion(afterJson);
      expect(motion.byCaptionId['cap-1']?.wordHighlight.mode, 'bounce');
      final words = doc.readProjectCaptionWords(afterJson)['cap-1']!;
      expect(words.map((w) => [w.text, w.startMs, w.endMs]).toList(), [
        ['Hello', 0, 400],
        ['World', 400, 1100],
        ['tail', 1800, 2000],
      ]);

      // Preview reads timeline extensions with startMs=0:
      // At playhead 2.0s (caption-local 500ms), 'World' [400, 1100) is active (index 1, scale 1200).
      final post = ctrl.evaluateDynamicCaptionPagePreview();
      expect(post.synced, isTrue);
      expect(post.activeCaptionId, 'cap-1');
      expect(post.activeWordIndex, 1);
      expect(post.motionFrame!.units[1].colorRole, 'highlight');
      expect(post.motionFrame!.units[1].scalePermille, 1200);

      // Playhead outside caption (1.1s < 1.5s): no highlight.
      session.playheadUs = 1100000;
      final outside = ctrl.evaluateDynamicCaptionPagePreview();
      expect(outside.activeCaptionId, isNull);
      expect(outside.activeWordIndex, isNull);

      // exportCaptionsHaveMotion synced to true!
      expect(session.exportCaptionsHaveMotion, isTrue);

      // Undo restores pre-sync state!
      session.undo();
      expect(doc.readProjectCaptionWords(ctrl.nleDocument.toJson()), isEmpty);
      expect(doc.readProjectCaptionMotion(ctrl.nleDocument.toJson()).byCaptionId, isEmpty);
    });

    test('refuses sync for absolute-only captions (does not create) and refuses when caption track is locked', () {
      final s1 = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q.of(1),
        captionDuration: doc.Q.of(2),
        anchorKind: 'absolute',
      );
      addTearDown(s1.dispose);
      final r1 = s1.professional.syncDynamicCaptionToTimeline();
      expect(r1.ok, isFalse);
      expect((s1.professional.nleDocument.toJson()['captions'] as List).length, 1);

      final s2 = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q.of(1),
        captionDuration: doc.Q.of(2),
        anchorKind: 'source',
        captionTrackLocked: true,
      );
      addTearDown(s2.dispose);
      final r2 = s2.professional.syncDynamicCaptionToTimeline();
      expect(r2.ok, isFalse);
      expect(doc.readProjectCaptionMotion(s2.professional.nleDocument.toJson()).byCaptionId, isEmpty);
    });
  });

  group('T4, T5, T6: captionBurnEnabled switch, export clone pinning, track mute, executionWired, corrupt refusal', () {
    test('captionBurnEnabled default false omits export captions; true pins style/motion/words and isolates later edits', () {
      final session = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q.of(1),
        captionDuration: doc.Q.of(2),
      );
      addTearDown(session.dispose);
      final ctrl = session.professional;
      ctrl.set('captionStyle', 'karaoke');
      ctrl.set('asrWords', [
        {'text': 'Hello', 'startMs': 200, 'endMs': 800, 'manualEdited': false},
      ]);
      expect(ctrl.syncDynamicCaptionToTimeline().ok, isTrue);

      // Default captionBurnEnabled == false
      expect(session.captionBurnEnabled, isFalse);
      ctrl.bindExportCloneForExportStart();
      final snapOff = ctrl.exportTimelineClone!.toNormalizedTimelineSnapshot();
      expect(snapOff.burnCaptions, isFalse);
      expect(snapOff.captionEntries, isEmpty);

      // Turn on captionBurnEnabled == true
      session.captionBurnEnabled = true;
      ctrl.bindExportCloneForExportStart();
      final pinnedClone = ctrl.exportTimelineClone!;
      final snapOn = pinnedClone.toNormalizedTimelineSnapshot();
      expect(snapOn.burnCaptions, isTrue);
      expect(snapOn.captionEntries.length, 1);
      expect(snapOn.captionMotionByCaptionId?['cap-1']?['wordHighlight']?['mode'], 'karaoke');
      expect(snapOn.captionWordsByCaptionId?['cap-1']?.length, 1);

      // Mutate session switch and motion AFTER enqueue -> pinnedClone unchanged!
      session.captionBurnEnabled = false;
      ctrl.set('captionStyle', 'typewriter');
      ctrl.syncDynamicCaptionToTimeline();
      final snapStillPinned = pinnedClone.toNormalizedTimelineSnapshot();
      expect(snapStillPinned.burnCaptions, isTrue);
      expect(snapStillPinned.captionMotionByCaptionId?['cap-1']?['wordHighlight']?['mode'], 'karaoke');
    });

    test('T5: muted caption track hides captions in export clone; captionBurnExecutionWired tracks compositor coverage', () {
      final session = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q.of(1),
        captionDuration: doc.Q.of(2),
        captionTrackMuted: true,
      );
      addTearDown(session.dispose);
      final ctrl = session.professional;
      expect(session.captionBurnExecutionWired, isFalse);

      session.captionBurnEnabled = true;
      ctrl.bindExportCloneForExportStart();
      expect(ctrl.exportTimelineClone!.toNormalizedTimelineSnapshot().captionEntries, isEmpty);

      ctrl.programCompositor = doc.S1ProgramCompositor(coverageForCaption: null);
      expect(session.captionBurnExecutionWired, isFalse);

      ctrl.programCompositor = doc.S1ProgramCompositor(
        coverageForCaption: ({
          required String captionId,
          required String text,
          required doc.CaptionCanvas canvas,
          required doc.CaptionMotionFrame motion,
        }) => doc.CaptionGlyphCoverage.skippedEmpty(),
      );
      expect(session.captionBurnExecutionWired, isTrue);
    });

    test('T6: corrupt caption style or words throws TEXT_STYLE_INVALID / CAPTION_MOTION_INVALID at export clone bind', () {
      final s1 = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q.of(1),
        captionDuration: doc.Q.of(2),
        extraExtensions: {
          doc.kCaptionStyleExtensionKey: {
            'schema': 'studio.captionStyle.v1',
            'byCaptionId': {
              'cap-1': {
                'enabled': true,
                'parameters': {'textColor': 'not-a-hex'},
              },
            },
          },
        },
      );
      addTearDown(s1.dispose);
      s1.captionBurnEnabled = true;
      expect(
        () => s1.professional.bindExportCloneForExportStart(),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'TEXT_STYLE_INVALID')),
      );

      final s2 = _sessionWithCaption(
        hostStart: doc.Q.of(1),
        captionStart: doc.Q.of(1),
        captionDuration: doc.Q.of(2),
        extraExtensions: {
          doc.kCaptionWordsExtensionKey: {
            'schema': doc.kCaptionWordsSchemaV1,
            'byCaptionId': {
              'cap-1': [
                {'text': 'bad', 'startMs': 500, 'endMs': 100},
              ],
            },
          },
        },
      );
      addTearDown(s2.dispose);
      s2.captionBurnEnabled = true;
      expect(
        () => s2.professional.bindExportCloneForExportStart(),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CAPTION_MOTION_INVALID')),
      );
    });
  });
}
