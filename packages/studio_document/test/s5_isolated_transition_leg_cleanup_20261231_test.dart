import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

const _maskHashA =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';
const _maskHashB =
    'sha256:2222222222222222222222222222222222222222222222222222222222222222';
const _fontHash =
    'sha256:3333333333333333333333333333333333333333333333333333333333333333';

Map<String, dynamic> _loadLocalVideo() {
  final candidates = [
    '../../fixtures/project/local-video.json',
    'fixtures/project/local-video.json',
  ];
  final f = candidates.map(File.new).firstWhere((f) => f.existsSync());
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

Map<String, dynamic> _buildRichDissolveDoc({bool multiTrack = false}) {
  final seed = _loadLocalVideo();
  final seedSeq = (seed['sequences'] as List).first as Map<String, dynamic>;
  final seedVTrack = (seedSeq['tracks'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((t) => t['kind'] == 'video');
  final baseVideoClip = Map<String, dynamic>.from(
    (seedVTrack['items'] as List).first as Map,
  );

  final leftV = jsonDecode(jsonEncode(baseVideoClip)) as Map<String, dynamic>;
  leftV['id'] = 'v-left';
  leftV['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()};
  leftV['sourceRange'] = {'start': Q.of(1, 2).toJson(), 'duration': Q.of(1).toJson()};

  final rightV = jsonDecode(jsonEncode(baseVideoClip)) as Map<String, dynamic>;
  rightV['id'] = 'v-right';
  rightV['timelineRange'] = {'start': Q.of(1).toJson(), 'duration': Q.of(1).toJson()};
  rightV['sourceRange'] = {'start': Q.of(1).toJson(), 'duration': Q.of(1).toJson()};

  seedVTrack['items'] = [leftV, rightV];
  seedSeq['duration'] = Q.of(2).toJson();

  final withDissolve = applyEdit(
    ProjectDocument.fromJson(seed),
    SetDissolve(
      'v-left',
      'v-right',
      Q(BigInt.one, BigInt.from(6)),
      Q(BigInt.one, BigInt.from(6)),
    ),
    newId: () => 't-dissolve-cleanup',
    nextVersion: (_) => '90',
  );

  final d = withDissolve.toJson();
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final seqId = seq['id'] as String;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final vItems = (videoTrack['items'] as List).cast<Map<String, dynamic>>();
  vItems[0]['linkGroupId'] = 'lg-left';
  vItems[0]['selectionGroupId'] = 'sg-pair';
  vItems[0]['effectIds'] = ['mask-left'];
  vItems[1]['linkGroupId'] = 'lg-right';
  vItems[1]['selectionGroupId'] = 'sg-pair';
  vItems[1]['effectIds'] = ['mask-right'];

  final asset = (d['assets'] as List).first as Map<String, dynamic>;
  final assetId = asset['id'] as String;
  final audioStreamId = '$assetId:stream-1';
  (asset['streams'] as List).add({
    'id': audioStreamId,
    'type': 'audio',
    'codec': 'aac',
    'profile': null,
    'width': null,
    'height': null,
    'pixelFormat': null,
    'color': null,
    'nominalFrameRate': null,
    'variableFrameRate': false,
    'rotationDeg': 0,
    'channels': 2,
    'channelLayout': 'stereo',
    'sampleRate': 48000,
    'startPTS': '0',
    'timeBase': {'n': '1', 'd': 48000},
    'duration': {'n': '3', 'd': 1},
  });

  Map<String, dynamic> makeAudioClip(String id, int startSec, Q srcStart, String lgId) {
    final c = jsonDecode(jsonEncode(baseVideoClip)) as Map<String, dynamic>;
    c['id'] = id;
    c['trackId'] = 'a-track-1';
    c['source'] = {
      'kind': 'asset',
      'id': assetId,
      'version': '1',
      'streamId': audioStreamId,
    };
    c['timelineRange'] = {'start': Q.of(startSec).toJson(), 'duration': Q.of(1).toJson()};
    c['sourceRange'] = {'start': srcStart.toJson(), 'duration': Q.of(1).toJson()};
    c['linkGroupId'] = lgId;
    c['selectionGroupId'] = null;
    c['effectIds'] = <String>[];
    return c;
  }

  if (multiTrack) {
    final upperClip = jsonDecode(jsonEncode(baseVideoClip)) as Map<String, dynamic>;
    upperClip['id'] = 'v-upper';
    upperClip['trackId'] = 'v-upper-track';
    upperClip['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(2).toJson()};
    upperClip['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(2).toJson()};
    upperClip['linkGroupId'] = null;
    upperClip['selectionGroupId'] = null;
    upperClip['effectIds'] = <String>[];
    tracks.add({
      'id': 'v-upper-track',
      'sequenceId': seqId,
      'kind': 'video',
      'name': 'V2',
      'order': 1,
      'muted': false,
      'solo': false,
      'locked': false,
      'syncLock': false,
      'targeted': false,
      'busId': null,
      'items': [upperClip],
    });
  }

  tracks.add({
    'id': 'a-track-1',
    'sequenceId': seqId,
    'kind': 'audio',
    'name': 'A1',
    'order': multiTrack ? 2 : 1,
    'muted': false,
    'solo': false,
    'locked': false,
    'syncLock': false,
    'targeted': false,
    'busId': 'bus-master',
    'items': [
      makeAudioClip('a-left', 0, Q.of(1, 2), 'lg-left'),
      makeAudioClip('a-right', 1, Q.of(1), 'lg-right'),
    ],
  });



  const captionTrackId = 'cap-track-1';
  tracks.add({
    'id': captionTrackId,
    'sequenceId': seqId,
    'kind': 'caption',
    'name': 'Captions',
    'order': multiTrack ? 3 : 2,
    'muted': false,
    'solo': false,
    'locked': false,
    'syncLock': false,
    'targeted': false,
    'busId': null,
    'items': <dynamic>[],
  });

  final blobs = (d['blobs'] as List).cast<Map<String, dynamic>>();
  blobs.addAll([
    {
      'hash': _maskHashA,
      'bytes': '16',
      'mime': 'image/png',
      'packagePath': 'originals/1111111111111111111111111111111111111111111111111111111111111111',
      'role': 'mask',
    },
    {
      'hash': _maskHashB,
      'bytes': '16',
      'mime': 'image/png',
      'packagePath': 'originals/2222222222222222222222222222222222222222222222222222222222222222',
      'role': 'mask',
    },
    {
      'hash': _fontHash,
      'bytes': '32',
      'mime': 'font/ttf',
      'packagePath': 'fonts/3333333333333333333333333333333333333333333333333333333333333333',
      'role': 'font',
    },
  ]);

  d['fontRefs'] = [
    {
      'id': 'font-1',
      'family': 'TestSans',
      'style': 'Regular',
      'hash': _fontHash,
      'licenseRef': null,
      'embedAllowed': true,
      'fallbackFamilies': <String>[],
    },
  ];
  d['defaultFontRef'] = 'font-1';

  d['linkGroups'] = [
    {
      'id': 'lg-left',
      'anchorClipId': 'v-left',
      'syncPolicy': 'preserve',
      'members': [
        {'clipId': 'v-left', 'offset': Q.of(0).toJson()},
        {'clipId': 'a-left', 'offset': Q.of(0).toJson()},
      ],
    },
    {
      'id': 'lg-right',
      'anchorClipId': 'v-right',
      'syncPolicy': 'preserve',
      'members': [
        {'clipId': 'v-right', 'offset': Q.of(0).toJson()},
        {'clipId': 'a-right', 'offset': Q.of(0).toJson()},
      ],
    },
  ];
  d['selectionGroups'] = [
    {
      'id': 'sg-pair',
      'memberClipIds': ['v-left', 'v-right'],
    },
  ];

  d['captions'] = [
    {
      'id': 'cap-left',
      'version': '1',
      'trackId': captionTrackId,
      'timelineRange': {'start': Q.of(1, 2).toJson(), 'duration': Q.of(1, 2).toJson()},
      'language': 'en',
      'text': 'Left caption',
      'speakerId': null,
      'styleEffectId': null,
      'anchor': {
        'kind': 'clipLocal',
        'clipId': 'v-left',
        'range': {'start': Q.of(1, 2).toJson(), 'duration': Q.of(1, 2).toJson()},
      },
      'words': <dynamic>[],
      'manualFields': <String>[],
    },
    {
      'id': 'cap-right',
      'version': '1',
      'trackId': captionTrackId,
      'timelineRange': {'start': Q.of(1).toJson(), 'duration': Q.of(1, 2).toJson()},
      'language': 'en',
      'text': 'Right caption',
      'speakerId': null,
      'styleEffectId': null,
      'anchor': {
        'kind': 'clipLocal',
        'clipId': 'v-right',
        'range': {'start': Q.of(0).toJson(), 'duration': Q.of(1, 2).toJson()},
      },
      'words': <dynamic>[],
      'manualFields': <String>[],
    },
    {
      'id': 'cap-abs',
      'version': '1',
      'trackId': captionTrackId,
      'timelineRange': {'start': Q.of(3, 2).toJson(), 'duration': Q.of(1, 2).toJson()},
      'language': 'en',
      'text': 'Absolute caption',
      'speakerId': null,
      'styleEffectId': null,
      'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
      'words': <dynamic>[],
      'manualFields': <String>[],
    },
  ];

  Map<String, dynamic> textStyleEffect(String id, String capId) => {
    'id': id,
    'version': '1',
    'owner': {'kind': 'caption', 'id': capId},
    'type': 'textStyle',
    'pluginVersion': '1.0.0',
    'enabled': true,
    'parameters': {
      'fontRef': 'font-1',
      'fontSizePx': 48.0,
      'fillRGBA': [1.0, 1.0, 1.0, 1.0],
      'strokePx': 2.0,
      'shadow': {
        'offsetX': 0.0,
        'offsetY': 2.0,
        'blurPx': 4.0,
        'rgba': [0.0, 0.0, 0.0, 0.7],
      },
      'lineHeight': 1.2,
      'letterSpacing': 0.0,
      'alignment': 'center',
      'layoutRect': [0.1, 0.8, 0.8, 0.15],
    },
    'keyframes': <dynamic>[],
    'extensions': <String, dynamic>{},
  };

  (d['effects'] as List).addAll([
    {
      'id': 'mask-left',
      'version': '1',
      'owner': {'kind': 'clip', 'id': 'v-left'},
      'type': 'mask',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {
        'blobHash': _maskHashA,
        'transform': [1, 0, 0, 1, 0, 0],
        'invert': false,
      },
      'keyframes': <dynamic>[],
      'extensions': <String, dynamic>{},
    },
    {
      'id': 'mask-right',
      'version': '1',
      'owner': {'kind': 'clip', 'id': 'v-right'},
      'type': 'mask',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {
        'blobHash': _maskHashB,
        'transform': [1, 0, 0, 1, 0, 0],
        'invert': false,
      },
      'keyframes': <dynamic>[],
      'extensions': <String, dynamic>{},
    },
    textStyleEffect('ts-left', 'cap-left'),
    textStyleEffect('ts-right', 'cap-right'),
    if (!multiTrack) textStyleEffect('ts-abs', 'cap-abs'),
  ]);

  return ProjectDocument.fromJson(d).toJson();
}

void main() {
  test('T11 document unit: projectJsonWithIsolatedTransitionLeg clears captions, caption textStyle effects, linkGroups, and selectionGroups across left/right legs and handle zones without mutating input', () {
    final docJson = _buildRichDissolveDoc();
    final beforeSnapshot = jsonEncode(docJson);
    final graphJson = jsonDecode(jsonEncode(docJson)) as Map<String, dynamic>;
    graphJson['effects'] = (graphJson['effects'] as List)
        .where((e) => !((e as Map)['owner'] is Map && (e['owner'] as Map)['kind'] == 'caption'))
        .toList();
    graphJson['blobs'] = (graphJson['blobs'] as List)
        .where((b) => (b as Map)['role'] != 'font')
        .toList();
    graphJson['fontRefs'] = <dynamic>[];
    graphJson['defaultFontRef'] = null;
    graphJson['captions'] = <dynamic>[];
    final graph = TimelineVideoGraph(
      ProjectDocument.fromJson(graphJson),
      allowSourceCanvasMismatch: true,
      ignoreCaptionsForSampling: true,
    );

    final leftHalfTime = Q.of(9, 10);
    final rightHalfTime = Q.of(11, 10);
    final ptFirstHalf = graph.sampleFrame(leftHalfTime);
    final ptSecondHalf = graph.sampleFrame(rightHalfTime);
    expect(ptFirstHalf.secondary, isNotNull);
    expect(ptSecondHalf.secondary, isNotNull);

    final cases = <({String label, TimelineVideoPoint leg, Q time, String expectedMaskHash})>[
      (label: 'left-in-first-half', leg: ptFirstHalf, time: leftHalfTime, expectedMaskHash: _maskHashA),
      (label: 'right-in-left-handle', leg: ptFirstHalf.secondary!, time: leftHalfTime, expectedMaskHash: _maskHashB),
      (label: 'left-in-right-handle', leg: ptSecondHalf, time: rightHalfTime, expectedMaskHash: _maskHashA),
      (label: 'right-in-second-half', leg: ptSecondHalf.secondary!, time: rightHalfTime, expectedMaskHash: _maskHashB),
      (label: 'left-interior', leg: graph.sampleFrame(Q.of(1, 2)), time: Q.of(1, 2), expectedMaskHash: _maskHashA),
      (label: 'right-interior', leg: graph.sampleFrame(Q.of(3, 2)), time: Q.of(3, 2), expectedMaskHash: _maskHashB),
    ];

    for (final c in cases) {
      final isolated = projectJsonWithIsolatedTransitionLeg(
        docJson,
        leg: c.leg,
        time: c.time,
      );

      expect(() => ProjectDocument.fromJson(isolated), returnsNormally, reason: c.label);
      expect(isolated['captions'], isEmpty, reason: c.label);
      expect(isolated['linkGroups'], isEmpty, reason: c.label);
      expect(isolated['selectionGroups'], isEmpty, reason: c.label);

      final effects = (isolated['effects'] as List).cast<Map>();
      expect(
        effects.where((e) => e['owner'] is Map && (e['owner'] as Map)['kind'] == 'caption'),
        isEmpty,
        reason: c.label,
      );
      expect(
        effects.any((e) => e['type'] == 'mask' && (e['parameters'] as Map)['blobHash'] == c.expectedMaskHash),
        isTrue,
        reason: c.label,
      );

      final blobs = (isolated['blobs'] as List).cast<Map>();
      expect(
        blobs.any((b) => b['role'] == 'mask' && b['hash'] == c.expectedMaskHash),
        isTrue,
        reason: c.label,
      );
      expect((isolated['fontRefs'] as List).length, 1, reason: c.label);

      var audioClipCount = 0;
      for (final s in (isolated['sequences'] as List).cast<Map>()) {
        for (final t in (s['tracks'] as List).cast<Map>()) {
          for (final item in (t['items'] as List).cast<Map>()) {
            if (item['source'] == null) {
              expect(item.containsKey('linkGroupId'), isFalse, reason: '${c.label} gap');
              expect(item.containsKey('selectionGroupId'), isFalse, reason: '${c.label} gap');
            } else {
              expect(item.containsKey('linkGroupId'), isTrue, reason: '${c.label} clip');
              expect(item['linkGroupId'], isNull, reason: '${c.label} clip');
              expect(item.containsKey('selectionGroupId'), isTrue, reason: '${c.label} clip');
              expect(item['selectionGroupId'], isNull, reason: '${c.label} clip');
              if (t['kind'] == 'audio') audioClipCount++;
            }
          }
        }
      }
      expect(audioClipCount, 2, reason: c.label);
    }

    // Also verify when styleEffectId is explicitly populated on captions:
    final withStyleIds = jsonDecode(jsonEncode(docJson)) as Map<String, dynamic>;
    final caps = (withStyleIds['captions'] as List).cast<Map<String, dynamic>>();
    caps[0]['styleEffectId'] = 'ts-left';
    caps[1]['styleEffectId'] = 'ts-right';
    caps[2]['styleEffectId'] = 'ts-abs';
    expect(() => ProjectDocument.fromJson(withStyleIds), returnsNormally);
    final isoStyled = projectJsonWithIsolatedTransitionLeg(
      withStyleIds,
      leg: ptFirstHalf.secondary!,
      time: leftHalfTime,
    );
    expect(() => ProjectDocument.fromJson(isoStyled), returnsNormally);
    expect(isoStyled['captions'], isEmpty);
    expect(
      (isoStyled['effects'] as List)
          .cast<Map>()
          .where((e) => e['owner'] is Map && (e['owner'] as Map)['kind'] == 'caption'),
      isEmpty,
    );

    expect(jsonEncode(docJson), beforeSnapshot);
  });

  test('T11 document unit: single-video-track slice extracted from multi-track document (bottom/upper) cleans captions and groups', () {
    final fullJson = _buildRichDissolveDoc(multiTrack: true);
    final videoTrack = Map<String, dynamic>.from(
      ((fullJson['sequences'] as List).first['tracks'] as List)
          .cast<Map>()
          .firstWhere((t) => t['kind'] == 'video'),
    );
    final singleJson = projectJsonWithSingleVideoTrack(
      projectJson: fullJson,
      videoTrack: videoTrack,
    );
    final graphJson = jsonDecode(jsonEncode(singleJson)) as Map<String, dynamic>;
    final gTracks = ((graphJson['sequences'] as List).first['tracks'] as List).cast<Map<String, dynamic>>();
    gTracks.sort((a, b) => (a['kind'] == 'video' ? 0 : 1).compareTo(b['kind'] == 'video' ? 0 : 1));
    graphJson['effects'] = (graphJson['effects'] as List)
        .where((e) => !((e as Map)['owner'] is Map && (e['owner'] as Map)['kind'] == 'caption'))
        .toList();
    graphJson['blobs'] = (graphJson['blobs'] as List)
        .where((b) => (b as Map)['role'] != 'font')
        .toList();
    graphJson['fontRefs'] = <dynamic>[];
    graphJson['defaultFontRef'] = null;
    graphJson['captions'] = <dynamic>[];
    final graph = TimelineVideoGraph(
      ProjectDocument.fromJson(graphJson),
      allowSourceCanvasMismatch: true,
      ignoreCaptionsForSampling: true,
    );
    final t = Q.of(9, 10);
    final pt = graph.sampleFrame(t);
    expect(pt.secondary, isNotNull);

    final isoRight = projectJsonWithIsolatedTransitionLeg(
      singleJson,
      leg: pt.secondary!,
      time: t,
    );
    expect(() => ProjectDocument.fromJson(isoRight), returnsNormally);
    expect(isoRight['captions'], isEmpty);
    expect(isoRight['linkGroups'], isEmpty);
    expect(isoRight['selectionGroups'], isEmpty);
  });
}
