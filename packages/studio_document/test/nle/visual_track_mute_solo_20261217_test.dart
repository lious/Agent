import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

ProjectDocument _baseDoc({bool withCaptionTrack = true, bool withSecondVideo = true}) {
  final raw = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  if (withSecondVideo) {
    final v1 = Map<String, dynamic>.from(
      tracks.firstWhere((t) => t['kind'] == 'video'),
    );
    v1['id'] = '01950000-0000-7000-8000-000000000202';
    v1['name'] = 'V2';
    v1['order'] = 2;
    v1['items'] = const <Object>[];
    tracks.add(v1);
  }
  if (withCaptionTrack) {
    tracks.add({
      'id': '01950000-0000-7000-8000-000000000301',
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'C1',
      'order': 3,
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
      'trackId': '01950000-0000-7000-8000-000000000301',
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
  return ProjectDocument.fromJson(raw);
}

ProjectDocument _edit(ProjectDocument doc, EditOperation op) {
  var tick = 0;
  return applyEdit(
    doc,
    op,
    newId: () => '01950000-0000-7000-8000-${(++tick).toString().padLeft(12, '0')}',
    nextVersion: (_) => '${++tick}',
  );
}

void main() {
  test('SetVisualTrackMuteSolo updates video and caption tracks, keeps syncLock false, and field-inverts cleanly', () {
    final doc = _baseDoc();
    final seq0 = (doc.toJson()['sequences'] as List).first as Map<String, dynamic>;
    final tracks = (seq0['tracks'] as List).cast<Map<String, dynamic>>();
    final origVideo = tracks.firstWhere((t) => t['kind'] == 'video');
    final videoId = origVideo['id'] as String;
    final origSyncLock = origVideo['syncLock'];
    const captionId = '01950000-0000-7000-8000-000000000301';

    final d1 = _edit(
      doc,
      SetVisualTrackMuteSolo(videoId, muted: true, solo: false),
    );
    final vAfter1 = ((d1.toJson()['sequences'][0]['tracks'] as List)
            .cast<Map<String, dynamic>>())
        .firstWhere((t) => t['id'] == videoId);
    expect(vAfter1['muted'], isTrue);
    expect(vAfter1['solo'], isFalse);
    expect(vAfter1['syncLock'], equals(origSyncLock));
    expect(() => requireLocalEditingWritable(d1), returnsNormally);

    final d2 = _edit(
      d1,
      const SetVisualTrackMuteSolo(captionId, muted: true, solo: false),
    );
    final cAfter = ((d2.toJson()['sequences'][0]['tracks'] as List)
            .cast<Map<String, dynamic>>())
        .firstWhere((t) => t['id'] == captionId);
    expect(cAfter['muted'], isTrue);
    expect(cAfter['syncLock'], isFalse);

    // Existing field-level invert undoes caption mute, then video mute, with no new InversePatch kind.
    final changes2 = documentFieldChanges(d1.toJson(), d2.toJson());
    expect(fieldInvertConflicts(d2.toJson(), changes2), isFalse);
    final u1 = ProjectDocument.fromJson(applyFieldInvert(d2.toJson(), changes2));
    final cUndo = ((u1.toJson()['sequences'][0]['tracks'] as List)
            .cast<Map<String, dynamic>>())
        .firstWhere((t) => t['id'] == captionId);
    expect(cUndo['muted'], isFalse);

    final changes1 = documentFieldChanges(doc.toJson(), d1.toJson());
    expect(fieldInvertConflicts(u1.toJson(), changes1), isFalse);
    final u2 = ProjectDocument.fromJson(applyFieldInvert(u1.toJson(), changes1));
    final vUndo = ((u2.toJson()['sequences'][0]['tracks'] as List)
            .cast<Map<String, dynamic>>())
        .firstWhere((t) => t['id'] == videoId);
    expect(vUndo['muted'], isFalse);
  });

  test('SetVisualTrackMuteSolo refuses audio tracks, locked tracks, missing tracks; busId still refused by admission', () {
    final doc = _baseDoc();
    final json = doc.toJson();
    final seq0 = (json['sequences'] as List).first as Map<String, dynamic>;
    final tracks = (seq0['tracks'] as List).cast<Map<String, dynamic>>();
    final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
    final videoId = videoTrack['id'] as String;
    tracks.add({
      'id': '01950000-0000-7000-8000-000000000501',
      'sequenceId': seq0['id'],
      'kind': 'audio',
      'name': 'A1',
      'order': 4,
      'locked': false,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': seq0['masterBusId'],
      'items': const <Object>[],
    });
    final withAudio = ProjectDocument.fromJson(json);

    // Audio track must stay on SetAudioTrackState.
    expect(
      () => _edit(
        withAudio,
        const SetVisualTrackMuteSolo(
          '01950000-0000-7000-8000-000000000501',
          muted: true,
          solo: false,
        ),
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'VISUAL_TRACK_REQUIRED'),
      ),
    );
    // SetAudioTrackState still works on audio track and refuses video track.
    final audioEdited = _edit(
      withAudio,
      const SetAudioTrackState(
        '01950000-0000-7000-8000-000000000501',
        muted: true,
        solo: false,
      ),
    );
    expect(audioEdited, isNotNull);
    expect(
      () => _edit(
        withAudio,
        SetAudioTrackState(videoId, muted: true, solo: false),
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'AUDIO_TRACK_REQUIRED'),
      ),
    );

    // Missing track -> TRACK_NOT_FOUND.
    expect(
      () => _edit(
        withAudio,
        const SetVisualTrackMuteSolo('missing-track', muted: true, solo: false),
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'TRACK_NOT_FOUND'),
      ),
    );

    // Locked video track -> FIELD_LOCKED.
    final locked = _edit(withAudio, SetTrackState(videoId, locked: true));
    expect(
      () => _edit(
        locked,
        SetVisualTrackMuteSolo(videoId, muted: true, solo: false),
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED'),
      ),
    );

    // busId != null on video track is still refused by local_admission.
    final badBusJson = doc.toJson();
    (((badBusJson['sequences'] as List).first as Map)['tracks'] as List)
        .firstWhere((t) => (t as Map)['kind'] == 'video')['busId'] = seq0['masterBusId'];
    expect(
      () => requireLocalEditingWritable(ProjectDocument.fromJson(badBusJson)),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'FEATURE_NOT_IMPLEMENTED'),
      ),
    );
  });

  test('visibleVideoTrackIds enforces independent video solo domain and muted-over-solo priority', () {
    Map<String, dynamic> seq(List<Map<String, dynamic>> tracks) => {'tracks': tracks};
    Map<String, dynamic> tr(String id, String kind, {bool muted = false, bool solo = false}) => {
      'id': id,
      'kind': kind,
      'muted': muted,
      'solo': solo,
    };

    expect(
      visibleVideoTrackIds(seq([tr('v1', 'video'), tr('v2', 'video')])),
      equals({'v1', 'v2'}),
    );
    // Audio/caption solo never hides video tracks.
    expect(
      visibleVideoTrackIds(seq([
        tr('v1', 'video'),
        tr('v2', 'video'),
        tr('a1', 'audio', solo: true),
        tr('c1', 'caption', solo: true),
      ])),
      equals({'v1', 'v2'}),
    );
    // Video solo hides non-solo video tracks.
    expect(
      visibleVideoTrackIds(seq([
        tr('v1', 'video', solo: true),
        tr('v2', 'video'),
      ])),
      equals({'v1'}),
    );
    // Muted wins over solo.
    expect(
      visibleVideoTrackIds(seq([
        tr('v1', 'video', muted: true, solo: true),
        tr('v2', 'video'),
      ])),
      isEmpty,
    );
    expect(
      visibleVideoTrackIds(seq([
        tr('v1', 'video', muted: true),
        tr('v2', 'video'),
      ])),
      equals({'v2'}),
    );
  });

  test('isCaptionTrackVisible and captionEntriesFromProjectJson visibleOnly respect muted and legacy backward compat', () {
    // Legacy project without any caption track defaults to visible.
    final noCapTrack = <String, dynamic>{
      'sequences': [
        {
          'tracks': [
            {'id': 'v1', 'kind': 'video', 'muted': false, 'solo': false},
          ],
        },
      ],
      'captions': [
        {
          'id': 'c1',
          'text': 'Legacy Cue',
          'timelineRange': {
            'start': {'n': '0', 'd': 1},
            'duration': {'n': '1', 'd': 1},
          },
        },
      ],
    };
    expect(isCaptionTrackVisibleInProject(noCapTrack), isTrue);
    expect(captionEntriesFromProjectJson(noCapTrack, visibleOnly: true).length, 1);

    // Explicit caption track muted=false is visible.
    final visibleCap = _baseDoc(withCaptionTrack: true);
    expect(isCaptionTrackVisibleInProject(visibleCap.toJson()), isTrue);
    expect(captionEntriesFromProjectJson(visibleCap.toJson(), visibleOnly: true).length, 1);

    // Explicit caption track muted=true hides program-frame captions, while default visibleOnly=false keeps sidecar entries.
    final mutedCap = _edit(
      visibleCap,
      const SetVisualTrackMuteSolo(
        '01950000-0000-7000-8000-000000000301',
        muted: true,
        solo: false,
      ),
    );
    expect(isCaptionTrackVisibleInProject(mutedCap.toJson()), isFalse);
    expect(captionEntriesFromProjectJson(mutedCap.toJson(), visibleOnly: true), isEmpty);
    expect(captionEntriesFromProjectJson(mutedCap.toJson()).length, 1);
  });
}
