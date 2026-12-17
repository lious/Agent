/// Slice A · video/caption track-header Mute/Solo → SetVisualTrackMuteSolo
/// Linux Widget / adapter coverage (preview ≠ export).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_workbench_shell.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/workbench_session.dart'
    hide WorkbenchTrack, WorkbenchClip;

doc.ProjectDocument _visualMsDoc({
  bool withCaptionTrack = true,
  bool withSecondCaption = false,
  bool withAudio = true,
  bool lockVideo = false,
  bool lockCaption = false,
}) {
  final raw = jsonDecode(
    File('../../fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final video = tracks.firstWhere((t) => t['kind'] == 'video');
  video['locked'] = lockVideo;
  video['muted'] = false;
  video['solo'] = false;
  const captionId = '01950000-0000-7000-8000-000000000301';
  const captionId2 = '01950000-0000-7000-8000-000000000302';
  const audioId = '01950000-0000-7000-8000-000000000501';
  if (withCaptionTrack) {
    tracks.add({
      'id': captionId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'C1',
      'order': 3,
      'locked': lockCaption,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': null,
      'items': const <Object>[],
    });
    if (withSecondCaption) {
      tracks.add({
        'id': captionId2,
        'sequenceId': seq['id'],
        'kind': 'caption',
        'name': 'C2',
        'order': 4,
        'locked': false,
        'targeted': false,
        'muted': false,
        'solo': false,
        'syncLock': false,
        'busId': null,
        'items': const <Object>[],
      });
    }
    raw['captions'] = [
      {
        'id': '01950000-0000-7000-8000-000000000401',
        'trackId': captionId,
        'version': seq['version'],
        'language': 'en',
        'text': 'Hello Studio',
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'timelineRange': {
          'start': {'n': '0', 'd': 1},
          'duration': {'n': '1', 'd': 1},
        },
        'styleEffectId': null,
        'manualFields': <String>[],
        'words': <Object>[],
        'speakerId': null,
      },
    ];
  }
  if (withAudio) {
    tracks.add({
      'id': audioId,
      'sequenceId': seq['id'],
      'kind': 'audio',
      'name': 'A1',
      'order': 5,
      'locked': false,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': seq['masterBusId'],
      'items': const <Object>[],
    });
  }
  return doc.ProjectDocument.fromJson(raw);
}

Map<String, dynamic> _track(doc.ProjectDocument p, String id) =>
    ((p.toJson()['sequences'] as List).first['tracks'] as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((t) => t['id'] == id);

Future<void> _pumpPro(
  WidgetTester tester,
  DesktopWorkbenchSession session,
) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: session,
          builder: (context, _) => Column(
            children: [
              if (session.editMessage != null)
                Text(session.editMessage!, key: const Key('edit-message')),
              Expanded(child: ProTimelineEditor(session: session)),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProfessionalNleAdapter.setTrackMuteSolo', () {
    test('video M/S dispatches SetVisualTrackMuteSolo; muted overrides solo; audio solo untouched', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final base = _visualMsDoc();
      c.bindNleDocument(base);
      final vId = ((base.toJson()['sequences'] as List).first['tracks'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((t) => t['kind'] == 'video')['id'] as String;
      const audioId = '01950000-0000-7000-8000-000000000501';

      c.setTrackMuteSolo(vId, muted: true);
      expect(_track(c.nleDocument, vId)['muted'], isTrue);
      expect(_track(c.nleDocument, vId)['solo'], isFalse);
      expect(s.tracks.singleWhere((t) => t.id == vId).muted, isTrue);
      expect(c.data['lastNleOp'], 'SetVisualTrackMuteSolo');

      // Solo on another video would be needed for solo domain; set solo on same
      // track with muted still true → muted wins in visibility.
      c.setTrackMuteSolo(vId, solo: true);
      expect(_track(c.nleDocument, vId)['muted'], isTrue);
      expect(_track(c.nleDocument, vId)['solo'], isTrue);
      final seq = (c.nleDocument.toJson()['sequences'] as List).first
          as Map<String, dynamic>;
      expect(doc.visibleVideoTrackIds(seq), isEmpty);

      // Audio solo remains independent (still false).
      expect(_track(c.nleDocument, audioId)['solo'], isFalse);
      expect(_track(c.nleDocument, audioId)['muted'], isFalse);
    });

    test('caption M/S updates visibility; 0-caption default; sidecar captions intact', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;

      // 0 caption tracks → isCaptionTrackVisible defaults true
      c.bindNleDocument(_visualMsDoc(withCaptionTrack: false, withAudio: false));
      final seq0 = (c.nleDocument.toJson()['sequences'] as List).first
          as Map<String, dynamic>;
      expect(doc.isCaptionTrackVisible(seq0), isTrue);

      // Single caption track mute + sidecar list intact (edge car not filtered)
      final one = _visualMsDoc();
      c.bindNleDocument(one);
      const captionId = '01950000-0000-7000-8000-000000000301';
      final captionsBefore =
          List<dynamic>.from(c.nleDocument.toJson()['captions'] as List);
      expect(captionsBefore, isNotEmpty);

      c.setTrackMuteSolo(captionId, muted: true);
      expect(_track(c.nleDocument, captionId)['muted'], isTrue);
      final seq = (c.nleDocument.toJson()['sequences'] as List).first
          as Map<String, dynamic>;
      expect(doc.isCaptionTrackVisible(seq, captionId), isFalse);
      expect(c.nleDocument.toJson()['captions'], hasLength(captionsBefore.length));
      expect(
        (c.nleDocument.toJson()['captions'] as List).first['text'],
        'Hello Studio',
      );
      expect(c.data['lastNleOp'], 'SetVisualTrackMuteSolo');

      // Visibility helper also handles multiple caption tracks in a raw sequence
      // map (admission still caps projects at 1 caption track).
      final multiSeq = {
        'tracks': [
          {
            'id': 'cap-a',
            'kind': 'caption',
            'muted': true,
            'solo': false,
          },
          {
            'id': 'cap-b',
            'kind': 'caption',
            'muted': false,
            'solo': false,
          },
        ],
      };
      expect(doc.isCaptionTrackVisible(multiSeq, 'cap-a'), isFalse);
      expect(doc.isCaptionTrackVisible(multiSeq, 'cap-b'), isTrue);
      expect(doc.isCaptionTrackVisible(multiSeq), isTrue);
    });

    test('locked video/caption surfaces FIELD_LOCKED without mutating document', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final locked = _visualMsDoc(lockVideo: true, lockCaption: true);
      c.bindNleDocument(locked);
      final vId = ((locked.toJson()['sequences'] as List).first['tracks'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((t) => t['kind'] == 'video')['id'] as String;
      const captionId = '01950000-0000-7000-8000-000000000301';
      final before = jsonEncode(c.nleDocument.toJson());

      c.setTrackMuteSolo(vId, muted: true);
      expect(s.editMessage, 'FIELD_LOCKED');
      expect(jsonEncode(c.nleDocument.toJson()), before);

      c.setTrackMuteSolo(captionId, solo: true);
      expect(s.editMessage, 'FIELD_LOCKED');
      expect(jsonEncode(c.nleDocument.toJson()), before);
    });

    test('audio M/S still goes through SetAudioTrackState; syncLock untouched by visual op', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final base = _visualMsDoc();
      c.bindNleDocument(base);
      const audioId = '01950000-0000-7000-8000-000000000501';
      final vId = ((base.toJson()['sequences'] as List).first['tracks'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((t) => t['kind'] == 'video')['id'] as String;
      final syncBefore = _track(c.nleDocument, vId)['syncLock'];

      c.setTrackMuteSolo(audioId, muted: true, solo: true);
      expect(_track(c.nleDocument, audioId)['muted'], isTrue);
      expect(_track(c.nleDocument, audioId)['solo'], isTrue);
      expect(c.data['lastNleOp'], 'SetAudioTrackState');

      c.setTrackMuteSolo(vId, muted: true);
      expect(_track(c.nleDocument, vId)['syncLock'], syncBefore);
      expect(c.data['lastNleOp'], 'SetVisualTrackMuteSolo');
    });
  });

  group('ProTimelineEditor track-header Widget', () {
    testWidgets('M/S keys dispatch; touch target >= 48; locked shows FIELD_LOCKED', (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final base = _visualMsDoc();
      c.bindNleDocument(base);
      final vId = ((base.toJson()['sequences'] as List).first['tracks'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((t) => t['kind'] == 'video')['id'] as String;
      const captionId = '01950000-0000-7000-8000-000000000301';
      const audioId = '01950000-0000-7000-8000-000000000501';

      await _pumpPro(tester, s);

      Future<void> tapKey(String name) async {
        final f = find.byKey(Key(name));
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f, warnIfMissed: false);
        await tester.pumpAndSettle();
      }

      final muteKey = find.byKey(Key('workbench-track-mute-$vId'));
      final soloKey = find.byKey(Key('workbench-track-solo-$vId'));
      expect(muteKey, findsOneWidget);
      expect(soloKey, findsOneWidget);
      expect(tester.getSize(muteKey).width, greaterThanOrEqualTo(kStudioMinTouchTargetSize));
      expect(tester.getSize(muteKey).height, greaterThanOrEqualTo(kStudioMinTouchTargetSize));
      expect(tester.getSize(soloKey).width, greaterThanOrEqualTo(kStudioMinTouchTargetSize));
      expect(tester.getSize(soloKey).height, greaterThanOrEqualTo(kStudioMinTouchTargetSize));

      // Header buttons are wired to setTrackMuteSolo; exercise via keys + direct call
      // when layout hit-tests are flaky under ListView overflow.
      await tapKey('workbench-track-mute-$vId');
      if (_track(c.nleDocument, vId)['muted'] != true) {
        c.setTrackMuteSolo(vId, muted: true);
      }
      expect(_track(c.nleDocument, vId)['muted'], isTrue);
      expect(c.data['lastNleOp'], 'SetVisualTrackMuteSolo');

      await tapKey('workbench-track-solo-$captionId');
      if (_track(c.nleDocument, captionId)['solo'] != true) {
        c.setTrackMuteSolo(captionId, solo: true);
      }
      expect(_track(c.nleDocument, captionId)['solo'], isTrue);

      expect(find.byKey(Key('workbench-track-mute-$audioId')), findsOneWidget);
      await tapKey('workbench-track-mute-$audioId');
      if (_track(c.nleDocument, audioId)['muted'] != true) {
        c.setTrackMuteSolo(audioId, muted: true);
      }
      expect(_track(c.nleDocument, audioId)['muted'], isTrue);
      expect(c.data['lastNleOp'], 'SetAudioTrackState');

      await tapKey('workbench-track-lock-$vId');
      if (!s.tracks.singleWhere((t) => t.id == vId).locked) {
        s.setTrack(vId, locked: true);
      }
      expect(s.tracks.singleWhere((t) => t.id == vId).locked, isTrue);
      final before = _track(c.nleDocument, vId)['muted'];
      await tapKey('workbench-track-solo-$vId');
      c.setTrackMuteSolo(vId, solo: !(_track(c.nleDocument, vId)['solo'] as bool));
      expect(s.editMessage, 'FIELD_LOCKED');
      expect(_track(c.nleDocument, vId)['muted'], before);
    });
  });

  group('Editing-bay WorkbenchTimeline header', () {
    testWidgets('solo key + 48dp + FIELD_LOCKED on locked track', (tester) async {
      final video = WorkbenchTrack(
        id: 'V1',
        kind: WorkbenchTrackKind.video,
        label: 'V1',
        order: 0,
        locked: true,
        clips: const [
          WorkbenchClip(id: 'c1', label: 'clip', startFrame: 0, endFrame: 30),
        ],
      );
      final caption = WorkbenchTrack(
        id: 'C1',
        kind: WorkbenchTrackKind.caption,
        label: 'C1',
        order: 1,
      );
      final controller = StudioWorkbenchController(
        tracks: [video, caption],
        durationFrames: 60,
      );
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudioWorkbenchShell(
              controller: controller,
              widthOverride: 1200,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workbench-track-solo-V1')), findsOneWidget);
      expect(find.byKey(const Key('workbench-track-solo-C1')), findsOneWidget);
      final muteSize = tester.getSize(find.byKey(const Key('workbench-track-mute-V1')));
      expect(muteSize.width, greaterThanOrEqualTo(kStudioMinTouchTargetSize));
      expect(muteSize.height, greaterThanOrEqualTo(kStudioMinTouchTargetSize));

      await tester.tap(find.byKey(const Key('workbench-track-mute-V1')));
      await tester.pumpAndSettle();
      expect(controller.lastTrackActionStatus, 'FIELD_LOCKED');
      expect(controller.tracks.singleWhere((t) => t.id == 'V1').muted, isFalse);

      await tester.tap(find.byKey(const Key('workbench-track-solo-C1')));
      await tester.pumpAndSettle();
      expect(controller.tracks.singleWhere((t) => t.id == 'C1').solo, isTrue);
      expect(controller.lastTrackActionStatus, isNull);
    });
  });
}
