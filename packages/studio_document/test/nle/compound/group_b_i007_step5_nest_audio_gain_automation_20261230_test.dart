import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher _throwsCode(String code, [String? detail]) {
  var m = isA<StudioException>().having((e) => e.code, 'code', code);
  if (detail != null) {
    m = m.having((e) => e.path, 'path', detail);
  }
  return throwsA(m);
}

const _baseProjectJson =
    r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-v1","kind":"video","name":"v1.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"60"},"height":1080,"id":"asset-v1:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":1920}],"version":"1"},{"contentFingerprint":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-a1","kind":"audio","name":"a1.wav","originalBlobHash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":"stereo","channels":2,"codec":"pcm_s16le","color":null,"duration":{"d":1,"n":"60"},"height":null,"id":"asset-a1:stream-0","nominalFrameRate":null,"pixelFormat":null,"profile":null,"rotationDeg":0,"sampleRate":48000,"startPTS":"0","timeBase":{"d":48000,"n":"1"},"type":"audio","variableFrameRate":false,"width":null}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"},{"bytes":"91961","hash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["asset-v1","asset-a1"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"rights-1","kind":"license","providerTermsRef":null,"statement":"test","territories":[],"verified":false}],"rootSequenceId":"seq-root","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":1080,"pixelAspect":{"d":1,"n":"1"},"width":1920},"duration":{"d":1,"n":"10"},"frameRate":{"d":1,"n":30},"id":"seq-root","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"vt-root","items":[],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"Step2 Test","transitions":[]}''';

Map<String, dynamic> _cloneBase() =>
    jsonDecode(_baseProjectJson) as Map<String, dynamic>;

Map<String, dynamic> _mkClip({
  required String id,
  required String trackId,
  required Q start,
  required Q duration,
  required String sourceKind,
  required String sourceId,
  String? streamId,
  String sourceVersion = '1',
  Q? sourceStart,
  Q? sourceDuration,
  Map<String, dynamic>? timeMap,
  List<String> effectIds = const [],
  bool enabled = true,
}) => {
  'candidateId': null,
  'effectIds': List<String>.from(effectIds),
  'enabled': enabled,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': id,
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': {
    'id': sourceId,
    'kind': sourceKind,
    'streamId': streamId,
    'version': sourceVersion,
  },
  'sourceRange': {
    'start': (sourceStart ?? Q.of(0)).toJson(),
    'duration': (sourceDuration ?? duration).toJson(),
  },
  'timeMap': timeMap ?? {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': {'start': start.toJson(), 'duration': duration.toJson()},
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _mkSequence({
  required String id,
  required Q duration,
  required List<Map<String, dynamic>> tracks,
  String version = '1',
  List<num> backgroundRGBA = const [0, 0, 0, 1],
}) => {
  'backgroundRGBA': backgroundRGBA,
  'canvas': {
    'height': 1080,
    'pixelAspect': {'d': 1, 'n': '1'},
    'width': 1920,
  },
  'duration': duration.toJson(),
  'frameRate': {'d': 1, 'n': 30},
  'id': id,
  'markerIds': <String>[],
  'masterBusId': 'bus-master',
  'name': id,
  'outputColor': 'rec709',
  'sampleRate': 48000,
  'tracks': tracks,
  'version': version,
  'workingColor': 'linear-rec709',
};

Map<String, dynamic> _mkTrack({
  required String id,
  required String sequenceId,
  required String kind,
  required List<Map<String, dynamic>> items,
  int order = 0,
  String? busId,
  bool muted = false,
  bool solo = false,
}) => {
  'busId': busId,
  'id': id,
  'items': items,
  'kind': kind,
  'locked': false,
  'muted': muted,
  'name': id,
  'order': order,
  'sequenceId': sequenceId,
  'solo': solo,
  'syncLock': true,
  'targeted': true,
};

Map<String, dynamic> _mkEffect({
  required String id,
  required String ownerKind,
  required String ownerId,
  required String type,
  required Map<String, dynamic> parameters,
  List<Map<String, dynamic>> keyframes = const [],
  bool enabled = true,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': ownerKind, 'id': ownerId},
  'type': type,
  'pluginVersion': '1.0.0',
  'enabled': enabled,
  'parameters': parameters,
  'keyframes': keyframes,
  'extensions': <String, dynamic>{},
};

// Historical pin fixture (same construction as Step 3 test).
const _baseDocJson =
    r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-v1","kind":"video","name":"v1.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"60"},"height":1080,"id":"asset-v1:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":1920}],"version":"1"},{"contentFingerprint":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-a1","kind":"audio","name":"a1.wav","originalBlobHash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":"stereo","channels":2,"codec":"pcm_s16le","color":null,"duration":{"d":1,"n":"60"},"height":null,"id":"asset-a1:stream-0","nominalFrameRate":null,"pixelFormat":null,"profile":null,"rotationDeg":0,"sampleRate":48000,"startPTS":"0","timeBase":{"d":48000,"n":"1"},"type":"audio","variableFrameRate":false,"width":null}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"},{"bytes":"91961","hash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["asset-v1","asset-a1"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"rights-1","kind":"license","providerTermsRef":null,"statement":"test","territories":[],"verified":false}],"rootSequenceId":"seq-root","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":1080,"pixelAspect":{"d":1,"n":"1"},"width":1920},"duration":{"d":1,"n":"4"},"frameRate":{"d":1,"n":30},"id":"seq-root","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"vt-root","items":[],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true},{"busId":"bus-master","id":"at-root","items":[],"kind":"audio","locked":false,"muted":false,"name":"Audio 1","order":1,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"Step3 Test","transitions":[]}''';

Map<String, dynamic> _clip({
  required String id,
  required String trackId,
  required Map<String, dynamic> source,
  required Q start,
  required Q duration,
  Q? sourceStart,
  Q? sourceDuration,
  Q? rate,
  List<String> effectIds = const [],
}) => {
  'candidateId': null,
  'effectIds': effectIds,
  'enabled': true,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': id,
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': source,
  'sourceRange': {
    'start': (sourceStart ?? Q.of(0)).toJson(),
    'duration': (sourceDuration ?? duration).toJson(),
  },
  'timeMap': {'kind': 'linear', 'rate': (rate ?? Q.of(1)).toJson()},
  'timelineRange': {'start': start.toJson(), 'duration': duration.toJson()},
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _sequence({
  required String id,
  required String version,
  required Q duration,
  required List<Map<String, dynamic>> tracks,
  List<double>? backgroundRGBA,
}) => {
  'backgroundRGBA': backgroundRGBA ?? [0, 0, 0, 1],
  'canvas': {
    'height': 1080,
    'pixelAspect': {'d': 1, 'n': '1'},
    'width': 1920,
  },
  'duration': duration.toJson(),
  'frameRate': {'d': 1, 'n': 30},
  'id': id,
  'markerIds': <String>[],
  'masterBusId': 'bus-master',
  'name': id,
  'outputColor': 'rec709',
  'sampleRate': 48000,
  'tracks': tracks,
  'version': version,
  'workingColor': 'linear-rec709',
};

Map<String, dynamic> _track({
  required String id,
  required String sequenceId,
  required String kind,
  required int order,
  required List<Map<String, dynamic>> items,
}) => {
  'busId': kind == 'audio' ? 'bus-master' : null,
  'id': id,
  'items': items,
  'kind': kind,
  'locked': false,
  'muted': false,
  'name': id,
  'order': order,
  'sequenceId': sequenceId,
  'solo': false,
  'syncLock': true,
  'targeted': true,
};

Map<String, dynamic> _opacityEffect(String id, String ownerClipId, double v) =>
    {
      'enabled': true,
      'id': id,
      'keyframes': <Map<String, dynamic>>[],
      'owner': {'id': ownerClipId, 'kind': 'clip'},
      'parameters': {'value': v},
      'extensions': <String, dynamic>{},
      'pluginVersion': '1.0.0',
      'type': 'opacity',
      'version': '1',
    };

Map<String, dynamic> _gainEffect(String id, String ownerClipId, double db) => {
  'enabled': true,
  'id': id,
  'keyframes': <Map<String, dynamic>>[],
  'owner': {'id': ownerClipId, 'kind': 'clip'},
  'parameters': {'gainDb': db},
  'extensions': <String, dynamic>{},
  'pluginVersion': '1.0.0',
  'type': 'gain',
  'version': '1',
};

/// Build a project with a child sequence at v1, snapshot it, then bump live
/// child to v2 (with different leaf sourceStart/gain) while root nest stays
/// pinned at v1.
({
  ProjectDocument project,
  Map<String, List<int>> snapshotBytes,
  String snapshotHash,
})
_buildHistoricalPinProject({
  bool deleteLiveChildSequence = false,
  bool deleteLiveAssets = false,
  bool mutateLiveAssetStream = false,
  bool addSnapshotTransitionOnChild = false,
  double parentOpacity = 1.0,
  bool addSpeedCurveOnParent = false,
}) {
  final d = jsonDecode(_baseDocJson) as Map<String, dynamic>;
  // Add a second video/audio asset that only exists in v1 snapshot if deleteLiveAssets
  (d['assets'] as List).add({
    'contentFingerprint': 'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    'externalLocator': null,
    'id': 'asset-v-old',
    'kind': 'video',
    'name': 'v-old.mp4',
    'originalBlobHash': 'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    'proxyRefs': <Object>[],
    'rightsId': 'rights-1',
    'status': 'ready',
    'streams': [
      {
        'channelLayout': null,
        'channels': null,
        'codec': 'h264',
        'color': {
          'alpha': 'none',
          'bitDepth': 8,
          'matrix': 'bt709',
          'primaries': 'bt709',
          'range': 'limited',
          'transfer': 'bt709',
        },
        'duration': {'d': 1, 'n': '60'},
        'height': 1080,
        'id': 'asset-v-old:stream-0',
        'nominalFrameRate': {'d': 1, 'n': 30},
        'pixelFormat': 'yuv420p',
        'profile': null,
        'rotationDeg': 0,
        'sampleRate': null,
        'startPTS': '0',
        'timeBase': {'d': 15360, 'n': '1'},
        'type': 'video',
        'variableFrameRate': false,
        'width': 1920,
      },
    ],
    'version': '1',
  });
  (d['assets'] as List).add({
    'contentFingerprint': 'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    'externalLocator': null,
    'id': 'asset-a-old',
    'kind': 'audio',
    'name': 'a-old.wav',
    'originalBlobHash': 'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    'proxyRefs': <Object>[],
    'rightsId': 'rights-1',
    'status': 'ready',
    'streams': [
      {
        'channelLayout': 'stereo',
        'channels': 2,
        'codec': 'pcm_s16le',
        'color': null,
        'duration': {'d': 1, 'n': '60'},
        'height': null,
        'id': 'asset-a-old:stream-0',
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
      },
    ],
    'version': '1',
  });
  (d['blobs'] as List).addAll([
    {
      'bytes': '91961',
      'hash': 'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'mime': 'application/octet-stream',
      'packagePath': 'originals/61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
    {
      'bytes': '91961',
      'hash': 'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'mime': 'application/octet-stream',
      'packagePath': 'originals/71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
  ]);
  ((d['rightsRecords'] as List).first['assetIds'] as List).addAll([
    'asset-v-old',
    'asset-a-old',
  ]);

  final childV1 = _sequence(
    id: 'seq-child',
    version: '1',
    duration: Q.of(6),
    backgroundRGBA: [1, 0, 0, 1],
    tracks: [
      _track(
        id: 'vt-child',
        sequenceId: 'seq-child',
        kind: 'video',
        order: 0,
        items: [
          _clip(
            id: 'leaf-v-hist',
            trackId: 'vt-child',
            source: {
              'id': 'asset-v-old',
              'kind': 'asset',
              'streamId': 'asset-v-old:stream-0',
              'version': '1',
            },
            start: Q.of(0),
            duration: Q.of(6),
            sourceStart: Q.of(2),
            sourceDuration: Q.of(6),
          ),
        ],
      ),
      _track(
        id: 'at-child',
        sequenceId: 'seq-child',
        kind: 'audio',
        order: 1,
        items: [
          _clip(
            id: 'leaf-a-hist',
            trackId: 'at-child',
            source: {
              'id': 'asset-a-old',
              'kind': 'asset',
              'streamId': 'asset-a-old:stream-0',
              'version': '1',
            },
            start: Q.of(0),
            duration: Q.of(6),
            sourceStart: Q.of(1),
            sourceDuration: Q.of(6),
            effectIds: ['fx-gain-hist'],
          ),
        ],
      ),
    ],
  );
  (d['sequences'] as List).add(childV1);
  (d['effects'] as List).add(_gainEffect('fx-gain-hist', 'leaf-a-hist', -6.0));
  if (addSnapshotTransitionOnChild) {
    final childVideoItems = ((childV1['tracks'] as List)[0]['items'] as List);
    (childVideoItems.first as Map)['timelineRange']['duration'] = Q
        .of(3)
        .toJson();
    (childVideoItems.first as Map)['sourceRange']['duration'] = Q
        .of(3)
        .toJson();
    childVideoItems.add(
      _clip(
        id: 'leaf-v-hist-2',
        trackId: 'vt-child',
        source: {
          'id': 'asset-v-old',
          'kind': 'asset',
          'streamId': 'asset-v-old:stream-0',
          'version': '1',
        },
        start: Q.of(3),
        duration: Q.of(3),
        sourceStart: Q.of(5),
        sourceDuration: Q.of(3),
      ),
    );
    (d['transitions'] as List).add({
      'after': Q.of(1, 2).toJson(),
      'before': Q.of(1, 2).toJson(),
      'curve': 'linear',
      'cut': Q.of(3).toJson(),
      'enabled': true,
      'id': 'tr-snap-1',
      'kind': 'dissolve',
      'leftClipId': 'leaf-v-hist',
      'missingHandlePolicy': 'reject',
      'rightClipId': 'leaf-v-hist-2',
      'sequenceId': 'seq-child',
      'trackId': 'vt-child',
      'version': '1',
    });
  }

  final parentEffects = <String>[];
  if (parentOpacity < 1.0) {
    parentEffects.add('fx-parent-op');
    (d['effects'] as List).add(
      _opacityEffect('fx-parent-op', 'nest-v', parentOpacity),
    );
  }
  if (addSpeedCurveOnParent) {
    parentEffects.add('fx-parent-speed');
    (d['requiredFeatures'] as List).add(speedCurveRequiredFeature);
    (d['effects'] as List).add({
      'enabled': true,
      'extensions': <String, dynamic>{},
      'id': 'fx-parent-speed',
      'keyframes': <Map<String, dynamic>>[],
      'owner': {'id': 'nest-v', 'kind': 'clip'},
      'parameters': {
        'points': [
          SpeedCurvePoint(Q.of(0), Q.of(1)).toJson(),
          SpeedCurvePoint(Q.of(4), Q.of(2)).toJson(),
        ],
      },
      'pluginVersion': '1.0.0',
      'type': 'studio.fx/speedCurve',
      'version': '1',
    });
  }

  ((d['sequences'][0]['tracks'] as List)[0]['items'] as List).add(
    _clip(
      id: 'nest-v',
      trackId: 'vt-root',
      source: {
        'id': 'seq-child',
        'kind': 'sequence',
        'streamId': null,
        'version': '1',
      },
      start: Q.of(0),
      duration: Q.of(4),
      sourceStart: Q.of(0),
      sourceDuration: addSpeedCurveOnParent ? Q.of(6) : Q.of(4),
      rate: addSpeedCurveOnParent ? Q.of(3, 2) : Q.of(1),
      effectIds: parentEffects,
    ),
  );
  ((d['sequences'][0]['tracks'] as List)[1]['items'] as List).add(
    _clip(
      id: 'nest-a',
      trackId: 'at-root',
      source: {
        'id': 'seq-child',
        'kind': 'sequence',
        'streamId': null,
        'version': '1',
      },
      start: Q.of(0),
      duration: Q.of(4),
      sourceStart: Q.of(0),
      sourceDuration: Q.of(4),
    ),
  );

  // Freeze v1 snapshot
  final snapDoc = ProjectDocument.fromJson(d);
  final rawSnap = utf8.encode(snapDoc.canonicalJson);
  final snapHash = rawBytesHash(rawSnap);

  // Now create live doc where seq-child is bumped to v2 (or deleted)
  final live = jsonDecode(jsonEncode(snapDoc.toJson())) as Map<String, dynamic>;
  (live['blobs'] as List).add({
    'bytes': rawSnap.length.toString(),
    'hash': snapHash,
    'mime': 'application/json',
    'packagePath': 'snapshots/${snapHash.substring(7)}',
    'role': 'snapshot',
  });
  (live['retainedSources'] as List).add({
    'definitionBlobHash': snapHash,
    'dependencyBlobHashes': [
      'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    ],
    'id': 'seq-child',
    'kind': 'sequence',
    'version': '1',
  });
  if (addSnapshotTransitionOnChild) {
    (live['transitions'] as List).clear();
  }

  if (deleteLiveChildSequence) {
    (live['sequences'] as List).removeWhere((s) => s['id'] == 'seq-child');
    (live['effects'] as List).removeWhere((e) => e['id'] == 'fx-gain-hist');
  } else {
    final liveChild = (live['sequences'] as List).cast<Map>().singleWhere(
      (s) => s['id'] == 'seq-child',
    );
    liveChild['version'] = '2';
    // Change live v2 child to use asset-v1 / asset-a1 and different sourceStart
    final vItem =
        ((liveChild['tracks'] as List)[0]['items'] as List).first as Map;
    vItem['source']['id'] = 'asset-v1';
    vItem['source']['streamId'] = 'asset-v1:stream-0';
    vItem['sourceRange']['start'] = Q.of(10).toJson();
    final aItem =
        ((liveChild['tracks'] as List)[1]['items'] as List).first as Map;
    aItem['source']['id'] = 'asset-a1';
    aItem['source']['streamId'] = 'asset-a1:stream-0';
    aItem['sourceRange']['start'] = Q.of(10).toJson();
  }

  if (deleteLiveAssets) {
    (live['assets'] as List).removeWhere(
      (a) => a['id'] == 'asset-v-old' || a['id'] == 'asset-a-old',
    );
    ((live['rightsRecords'] as List).first['assetIds'] as List).removeWhere(
      (id) => id == 'asset-v-old' || id == 'asset-a-old',
    );
  } else if (mutateLiveAssetStream) {
    final vOld = (live['assets'] as List).cast<Map>().singleWhere(
      (a) => a['id'] == 'asset-v-old',
    );
    vOld['name'] = 'mutated-live-v-old.mp4';
    ((vOld['streams'] as List).first as Map)['width'] = 640;
    ((vOld['streams'] as List).first as Map)['height'] = 360;
  }

  return (
    project: ProjectDocument.fromJson(live),
    snapshotBytes: {snapHash: rawSnap},
    snapshotHash: snapHash,
  );
}

Map<String, dynamic> _kf(
  Q t,
  double v, [
  String interp = 'linear',
  Object? easing,
]) => {
  'id': 'kf-${t.n}-${t.d}-$v-$interp',
  'param': 'gainDb',
  'localTime': t.toJson(),
  'value': v,
  'interpolation': interp,
  'easing': easing,
};

/// Root audio nest nest-a1 (rate / source window) -> child seq-child
/// with one audio leaf leaf-a1.
Map<String, dynamic> _proj({
  Q? nestRate,
  Q? nestStart,
  Q? nestDur,
  Q? nestSrcStart,
  Q? nestSrcDur,
  Q? leafStart,
  Q? leafDur,
  List<Map<String, dynamic>> nestKfs = const [],
  double nestStatic = 0,
  bool nestHasGain = false,
  bool nestGainEnabled = true,
  List<Map<String, dynamic>> leafKfs = const [],
  double leafStatic = 0,
  bool leafHasGain = false,
  bool leafGainEnabled = true,
  Q? childDur,
}) {
  final d = _cloneBase();
  final rate = nestRate ?? Q.of(1);
  final nd = nestDur ?? Q.of(4);
  (d['sequences'] as List).add(
    _mkSequence(
      id: 'seq-child',
      duration: childDur ?? Q.of(8),
      tracks: [
        _mkTrack(
          id: 'at-child',
          sequenceId: 'seq-child',
          kind: 'audio',
          busId: 'bus-master',
          items: [
            _mkClip(
              id: 'leaf-a1',
              trackId: 'at-child',
              start: leafStart ?? Q.of(0),
              duration: leafDur ?? Q.of(8),
              sourceKind: 'asset',
              sourceId: 'asset-a1',
              streamId: 'asset-a1:stream-0',
              effectIds: leafHasGain ? ['fx-leaf'] : [],
            ),
          ],
        ),
      ],
    ),
  );
  (d['sequences'][0]['tracks'] as List).add(
    _mkTrack(
      id: 'at-root',
      sequenceId: 'seq-root',
      kind: 'audio',
      busId: 'bus-master',
      order: 1,
      items: [
        _mkClip(
          id: 'nest-a1',
          trackId: 'at-root',
          start: nestStart ?? Q.of(0),
          duration: nd,
          sourceKind: 'sequence',
          sourceId: 'seq-child',
          sourceStart: nestSrcStart,
          sourceDuration: nestSrcDur ?? (nd * rate),
          timeMap: {'kind': 'linear', 'rate': rate.toJson()},
          effectIds: nestHasGain ? ['fx-nest'] : [],
        ),
      ],
    ),
  );
  if (nestHasGain) {
    (d['effects'] as List).add(
      _mkEffect(
        id: 'fx-nest',
        ownerKind: 'clip',
        ownerId: 'nest-a1',
        type: 'gain',
        parameters: {'gainDb': nestStatic},
        keyframes: nestKfs,
        enabled: nestGainEnabled,
      ),
    );
  }
  if (leafHasGain) {
    (d['effects'] as List).add(
      _mkEffect(
        id: 'fx-leaf',
        ownerKind: 'clip',
        ownerId: 'leaf-a1',
        type: 'gain',
        parameters: {'gainDb': leafStatic},
        keyframes: leafKfs,
        enabled: leafGainEnabled,
      ),
    );
  }
  return d;
}

List<ResolvedNestedAudioContribution> _auto(Map<String, dynamic> d) =>
    resolveNestedProgramAudioContributions(
      d,
      includeEmbeddedAudioInProgramAudio: false,
      allowGainAutomation: true,
    ).where((c) => c.isNested).toList();

List<(Q, double, String)> _pts(ResolvedNestedAudioContribution c) {
  final a = c.automation;
  if (a == null) return const [];
  return [
    for (final p in a['points'] as List)
      (
        Q.fromJson(Map<String, dynamic>.from((p as Map)['time'] as Map)),
        (p['db'] as num).toDouble(),
        p['interpolation'] as String,
      ),
  ];
}

void _expectPts(
  ResolvedNestedAudioContribution c,
  List<(Q, double, String)> expected,
) {
  final got = _pts(c);
  expect(got.length, expected.length, reason: 'points $got');
  for (var i = 0; i < expected.length; i++) {
    expect(got[i].$1, expected[i].$1, reason: 'time[$i] got $got');
    expect(got[i].$2, closeTo(expected[i].$2, 1e-9), reason: 'db[$i] $got');
    expect(got[i].$3, expected[i].$3, reason: 'interp[$i] $got');
  }
  for (var i = 1; i < got.length; i++) {
    expect(got[i].$1 > got[i - 1].$1, isTrue, reason: 'strict order $got');
  }
}

final _rejectAuto = _throwsCode(
  'UNSUPPORTED_EDIT_TECHNIQUE',
  'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
);

/// Mix the nested segment fields through pure-Dart mix48k with unity PCM.
Float32List _mix(
  Map<String, dynamic> d,
  ResolvedNestedAudioContribution c,
  int frames,
) {
  final fields = nestedAudioSegmentFields(d, c);
  final segment = <String, dynamic>{...fields, 'busId': 'bus-master'};
  final samples = Float32List(frames * 2)..fillRange(0, frames * 2, 1.0);
  final input = pcmInputFromAudioSegment(
    segment: segment,
    samples: samples,
    defaultBusId: 'bus-master',
  );
  final graph = AudioBusGraph([
    AudioBus(id: 'bus-master', inputs: []),
  ], 'bus-master');
  return mix48k(graph, [input], timelineStart: c.rootStart).interleavedStereo;
}

double _amp(double db) => math.pow(10, db / 20).toDouble();

void main() {
  group('T1: basic fades, rate mapping, unsorted keyframes, late leaf', () {
    test('1x nested leaf fade-in emits gainDb 0 + exact automation; unsorted == sorted', () {
      final sorted = _proj(
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), -24), _kf(Q.of(2), 0)],
      );
      final unsorted = _proj(
        leafHasGain: true,
        leafKfs: [_kf(Q.of(2), 0), _kf(Q.of(0), -24)],
      );
      final a = _auto(sorted).single;
      final b = _auto(unsorted).single;
      expect(a.composedGainDb, 0.0);
      _expectPts(a, [
        (Q.of(0), -24.0, 'linear'),
        (Q.of(2), 0.0, 'hold'),
        (Q.of(4), 0.0, 'hold'),
      ]);
      expect(_pts(b), _pts(a));
      final fields = nestedAudioSegmentFields(sorted, a);
      expect(fields['gainDb'], 0.0);
      expect(fields['automation'], a.automation);
      expect(fields['sourceAnchored'], false);
    });

    test('2x root nest keyframes + leaf keyframes compose to 0 dB at 0s and -12 dB at 1s', () {
      final d = _proj(
        nestRate: Q.of(2),
        nestSrcDur: Q.of(8),
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(1), -6)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(2), -6)],
      );
      final c = _auto(d).single;
      expect(c.effectiveRate, Q.of(2));
      expect(c.composedGainDb, 0.0);
      _expectPts(c, [
        (Q.of(0), 0.0, 'linear'),
        (Q.of(1), -12.0, 'hold'),
        (Q.of(4), -12.0, 'hold'),
      ]);
    });

    test('ancestor keyframe on late-starting leaf lands at segment-relative 1s (not 3s)', () {
      final d = _proj(
        nestDur: Q.of(4),
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(3), -6)],
        childDur: Q.of(4),
      );
      final items = d['sequences'][1]['tracks'][0]['items'] as List;
      items
        ..clear()
        ..add(
          _mkClip(
            id: 'leaf-1',
            trackId: 'at-child',
            start: Q.of(0),
            duration: Q.of(2),
            sourceKind: 'asset',
            sourceId: 'asset-a1',
            streamId: 'asset-a1:stream-0',
          ),
        )
        ..add(
          _mkClip(
            id: 'leaf-2',
            trackId: 'at-child',
            start: Q.of(2),
            duration: Q.of(2),
            sourceKind: 'asset',
            sourceId: 'asset-a1',
            streamId: 'asset-a1:stream-0',
          ),
        );
      final cs = _auto(d);
      expect(cs.length, 2);
      final leaf2 = cs.singleWhere((c) => c.leafClipId == 'leaf-2');
      expect(leaf2.rootStart, Q.of(2));
      _expectPts(leaf2, [
        (Q.of(0), -4.0, 'linear'),
        (Q.of(1), -6.0, 'hold'),
        (Q.of(2), -6.0, 'hold'),
      ]);
      final leaf1 = cs.singleWhere((c) => c.leafClipId == 'leaf-1');
      _expectPts(leaf1, [(Q.of(0), 0.0, 'linear'), (Q.of(2), -4.0, 'hold')]);
    });

    test('default allowGainAutomation false keeps Step 2 refusal', () {
      final d = _proj(
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), -24), _kf(Q.of(2), 0)],
      );
      expect(
        () => resolveNestedProgramAudioContributions(
          d,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        _rejectAuto,
      );
      final n = _proj(
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(1), -6)],
      );
      expect(
        () => resolveNestedProgramAudioContributions(
          n,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        _rejectAuto,
      );
    });

    test('static-only chain keeps Step 2 gainDb and no automation field', () {
      final d = _proj(
        nestHasGain: true,
        nestStatic: -3,
        leafHasGain: true,
        leafStatic: -2,
      );
      final c = _auto(d).single;
      expect(c.automation, isNull);
      expect(c.composedGainDb, -5.0);
      expect(nestedAudioSegmentFields(d, c).containsKey('automation'), isFalse);
    });
  });

  group('T2: crop window, mixed hold/linear, off-grid jumps, limit crossings', () {
    test('cropped nest window [1s, 3s] interpolates boundaries and rebases to [0, 2s]', () {
      final d = _proj(
        nestDur: Q.of(2),
        nestSrcStart: Q.of(1),
        nestSrcDur: Q.of(2),
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(4), -8)],
      );
      final c = _auto(d).single;
      expect(c.rootStart, Q.of(0));
      expect(c.rootDuration, Q.of(2));
      _expectPts(c, [(Q.of(0), -2.0, 'linear'), (Q.of(2), -6.0, 'hold')]);
    });

    test('mixed hold + linear: -6 dB at 0.5s, -11.99975 dB at sample 47999, -18 dB at 1s', () {
      final d = _proj(
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0, 'hold'), _kf(Q.of(1), -6)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(1), -12)],
      );
      final c = _auto(d).single;
      _expectPts(c, [
        (Q.of(0), 0.0, 'linear'),
        (Q.of(47999, 48000), -11.99975, 'hold'),
        (Q.of(1), -18.0, 'hold'),
        (Q.of(4), -18.0, 'hold'),
      ]);
    });

    test('2x off-grid hold jump at 0.5/48000..1.5/48000 keeps sample 1/48000 on the ramp', () {
      final d = _proj(
        nestRate: Q.of(2),
        nestDur: Q.of(2),
        nestSrcDur: Q.of(4),
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(4, 48000), -12)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(1, 48000), 0, 'hold'), _kf(Q.of(3, 48000), -6)],
      );
      final c = _auto(d).single;
      _expectPts(c, [
        (Q.of(0), 0.0, 'linear'),
        (Q.of(1, 96000), -1.5, 'linear'),
        (Q.of(1, 48000), -3.0, 'hold'),
        (Q.of(1, 32000), -10.5, 'linear'),
        (Q.of(1, 12000), -18.0, 'hold'),
        (Q.of(2), -18.0, 'hold'),
      ]);
    });

    test(
      'sub-sample interval [0.2/48000, 0.8/48000] degenerates left end to hold',
      () {
        final d = _proj(
          nestRate: Q.of(5),
          nestDur: Q.of(1),
          nestSrcDur: Q.of(5),
          nestHasGain: true,
          nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(5, 48000), -12)],
          leafHasGain: true,
          leafKfs: [_kf(Q.of(1, 48000), 0, 'hold'), _kf(Q.of(4, 48000), -6)],
        );
        final c = _auto(d).single;
        _expectPts(c, [
          (Q.of(0), 0.0, 'linear'),
          (Q.of(1, 240000), -0.48, 'hold'),
          (Q.of(1, 60000), -7.92, 'linear'),
          (Q.of(1, 9600), -18.0, 'hold'),
          (Q.of(1), -18.0, 'hold'),
        ]);
      },
    );

    test(
      '+12 dB limit crossing inserted at exact 2/3 s and clamped flat after',
      () {
        final d = _proj(
          nestHasGain: true,
          nestStatic: 8,
          leafHasGain: true,
          leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(2), 12)],
        );
        final c = _auto(d).single;
        _expectPts(c, [
          (Q.of(0), 8.0, 'linear'),
          (Q.of(2, 3), 12.0, 'hold'),
          (Q.of(2), 12.0, 'hold'),
          (Q.of(4), 12.0, 'hold'),
        ]);
      },
    );

    test('dual -96/+12 crossing in one interval stays strictly ascending', () {
      final d = _proj(
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), -96), _kf(Q.of(2), 12)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), -96), _kf(Q.of(2), 12)],
      );
      final c = _auto(d).single;
      _expectPts(c, [
        (Q.of(0), -96.0, 'hold'),
        (Q.of(8, 9), -96.0, 'linear'),
        (Q.of(17, 9), 12.0, 'hold'),
        (Q.of(2), 12.0, 'hold'),
        (Q.of(4), 12.0, 'hold'),
      ]);
      final env = gainEnvelopeFromAudioSegmentJson(c.automation);
      expect(env, isNotNull);
    });

    test('crossing tight against a breakpoint keeps strict ordering', () {
      final d = _proj(
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(1), 12)],
        leafHasGain: true,
        leafStatic: 0.0000001,
      );
      final c = _auto(d).single;
      final pts = _pts(c);
      for (var i = 1; i < pts.length; i++) {
        expect(pts[i].$1 > pts[i - 1].$1, isTrue, reason: '$pts');
      }
      expect(gainEnvelopeFromAudioSegmentJson(c.automation), isNotNull);
      final cross = pts.firstWhere((p) => p.$1 > Q.of(0) && p.$1 < Q.of(1));
      expect(cross.$2, closeTo(12.0, 1e-9));
      final expected = (12 - 0.0000001) / 12;
      expect(
        cross.$1.n.toDouble() / cross.$1.d.toDouble(),
        closeTo(expected, 1e-12),
      );
    });
  });

  group('T3: pure-Dart mix48k PCM verification', () {
    test('1x fade-in, 2x composition, +12 crossing and off-grid hold jump match analytic dB', () {
      final d1 = _proj(
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), -24), _kf(Q.of(2), 0)],
      );
      final c1 = _auto(d1).single;
      final m1 = _mix(d1, c1, 3 * 48000);
      for (final f in [0, 12000, 48000, 96000, 143999]) {
        final t = f / 48000;
        final db = t >= 2 ? 0.0 : -24 + 24 * t / 2;
        expect(m1[f * 2], closeTo(_amp(db), 1e-4), reason: 'fade f=$f');
      }

      final d2 = _proj(
        nestRate: Q.of(2),
        nestSrcDur: Q.of(8),
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(1), -6)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(2), -6)],
      );
      final c2 = _auto(d2).single;
      final m2 = _mix(d2, c2, 2 * 48000);
      for (final f in [0, 24000, 48000, 95999]) {
        final t = f / 48000;
        final db = t >= 1 ? -12.0 : -12.0 * t;
        expect(m2[f * 2], closeTo(_amp(db), 1e-4), reason: '2x f=$f');
      }

      final d3 = _proj(
        nestHasGain: true,
        nestStatic: 8,
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(2), 12)],
      );
      final c3 = _auto(d3).single;
      final m3 = _mix(d3, c3, 3 * 48000);
      for (final f in [0, 16000, 32000, 48000, 96000, 143999]) {
        final t = f / 48000;
        final db = math.min(12.0, 8 + 6 * t);
        expect(m3[f * 2], closeTo(_amp(db), 1e-4), reason: 'limit f=$f');
      }

      final d4 = _proj(
        nestRate: Q.of(2),
        nestDur: Q.of(2),
        nestSrcDur: Q.of(4),
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(4, 48000), -12)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(1, 48000), 0, 'hold'), _kf(Q.of(3, 48000), -6)],
      );
      final c4 = _auto(d4).single;
      final m4 = _mix(d4, c4, 16);
      for (var f = 0; f < 16; f++) {
        final nestDb = f >= 4 ? -12.0 : -3.0 * f;
        final leafDb = f >= 2 ? -6.0 : 0.0; // jump at 1.5/48000
        final db = nestDb + leafDb;
        expect(m4[f * 2], closeTo(_amp(db), 1e-4), reason: 'offgrid f=$f');
      }

      final d5 = _proj(
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0, 'hold'), _kf(Q.of(1), -6)],
        leafHasGain: true,
        leafKfs: [_kf(Q.of(0), 0), _kf(Q.of(1), -12)],
      );
      final c5 = _auto(d5).single;
      final m5 = _mix(d5, c5, 48000 * 2);
      for (final f in [0, 24000, 47999, 48000, 48001]) {
        final leaf = f >= 48000 ? -12.0 : -12.0 * f / 48000;
        final nest = f >= 48000 ? -6.0 : 0.0;
        expect(
          m5[f * 2],
          closeTo(_amp(leaf + nest), 1e-4),
          reason: 'mixed f=$f',
        );
      }
    });
  });

  group('T4: historical pin + validation rejections', () {
    test('historical pin snapshot with gain keyframes projects and leaves input hash unchanged', () {
      final fx = _buildHistoricalPinProject();
      final live = fx.project.toJson();
      final snap = jsonDecode(
        utf8.decode(fx.snapshotBytes[fx.snapshotHash]!),
      ) as Map<String, dynamic>;
      final snapFx = (snap['effects'] as List).cast<Map>().singleWhere(
        (e) => e['id'] == 'fx-gain-hist',
      );
      snapFx['keyframes'] = [_kf(Q.of(0), -12), _kf(Q.of(2), 0)];
      final rawSnap = utf8.encode(ProjectDocument.fromJson(snap).canonicalJson);
      final snapHash = rawBytesHash(rawSnap);
      final blob = (live['blobs'] as List).cast<Map>().singleWhere(
        (b) => b['hash'] == fx.snapshotHash,
      );
      blob['hash'] = snapHash;
      blob['bytes'] = rawSnap.length.toString();
      blob['packagePath'] = 'snapshots/${snapHash.substring(7)}';
      (live['retainedSources'] as List).cast<Map>().singleWhere(
        (r) => r['definitionBlobHash'] == fx.snapshotHash,
      )['definitionBlobHash'] = snapHash;

      final project = ProjectDocument.fromJson(live);
      final before = project.hash;
      final d = project.toJson();
      expect(
        () => resolveNestedProgramAudioContributions(
          d,
          includeEmbeddedAudioInProgramAudio: false,
          snapshotBytes: {snapHash: rawSnap},
        ),
        _rejectAuto,
      );
      final cs = resolveNestedProgramAudioContributions(
        d,
        includeEmbeddedAudioInProgramAudio: false,
        snapshotBytes: {snapHash: rawSnap},
        allowGainAutomation: true,
      ).where((c) => c.isNested).toList();
      expect(cs.single.leafAssetId, 'asset-a-old');
      expect(cs.single.sourceDocumentJson, isNotNull);
      expect(cs.single.composedGainDb, 0.0);
      expect(cs.single.automation, isNotNull);
      expect(project.hash, before);
    });

    test('validation rejections propagate from validatedGainPoints', () {
      final cases = <(List<Map<String, dynamic>>, String)>[
        ([_kf(Q.of(1, 44100), -3)], 'KEYFRAME_NOT_ON_SAMPLE'),
        ([_kf(Q.of(-1), -3)], 'KEYFRAME_OUT_OF_RANGE'),
        ([_kf(Q.of(9), -3)], 'KEYFRAME_OUT_OF_RANGE'),
        ([_kf(Q.of(1), -3), _kf(Q.of(1), -4)], 'DUPLICATE_KEYFRAME'),
        ([_kf(Q.of(1), 13)], 'AUDIO_PARAMETER_RANGE'),
        ([_kf(Q.of(1), -97)], 'AUDIO_PARAMETER_RANGE'),
        ([_kf(Q.of(1), -3, 'linear', 'easeIn')], 'UNSUPPORTED_EDIT_TECHNIQUE'),
        (
          [for (var i = 0; i <= 256; i++) _kf(Q.of(i, 48000), -3)],
          'GAIN_KEYFRAME_LIMIT',
        ),
      ];
      for (final (kfs, code) in cases) {
        final d = _proj(leafHasGain: true, leafKfs: kfs);
        expect(() => _auto(d), _throwsCode(code), reason: code);
      }
    });

    test('speedCurve, piecewise and injected curves stay refused', () {
      final p = _proj(leafHasGain: true, leafKfs: [_kf(Q.of(0), -3)]);
      p['_clipAudioGainCurvesByClipId'] = {
        'leaf-a1': {
          'points': [
            {'t': 0.0, 'gainDb': 0.0},
            {'t': 1.0, 'gainDb': -3.0},
          ],
        },
      };
      expect(() => _auto(p), _rejectAuto);

      final pw = _proj(leafHasGain: true, leafKfs: [_kf(Q.of(0), -3)]);
      final leaf = pw['sequences'][1]['tracks'][0]['items'][0] as Map;
      leaf['timeMap'] = {'kind': 'piecewise', 'segments': <Object>[]};
      expect(
        () => _auto(pw),
        throwsA(
          isA<StudioException>().having(
            (e) => e.path,
            'path',
            'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
          ),
        ),
      );

      final sc = _proj(nestHasGain: true, nestKfs: [_kf(Q.of(0), -3)]);
      (sc['effects'] as List).add(
        _mkEffect(
          id: 'fx-speed',
          ownerKind: 'clip',
          ownerId: 'nest-a1',
          type: 'studio.fx/speedCurve',
          parameters: {'points': <Object>[]},
        ),
      );
      (((sc['sequences'][0]['tracks'] as List).last
                  as Map)['items'][0]['effectIds']
              as List)
          .add('fx-speed');
      expect(() => _auto(sc), throwsA(isA<StudioException>()));
    });

    test('disabled keyframed gain contributes 0 dB and does not automate', () {
      final d = _proj(
        leafHasGain: true,
        leafGainEnabled: false,
        leafKfs: [_kf(Q.of(0), -12), _kf(Q.of(2), 0)],
        nestHasGain: true,
        nestStatic: -3,
      );
      final c = _auto(d).single;
      expect(c.automation, isNull);
      expect(c.composedGainDb, -3.0);
    });

    test('keyframed gain ignores parameters.gainDb', () {
      final d = _proj(
        leafHasGain: true,
        leafStatic: 5,
        leafKfs: [_kf(Q.of(0), -12), _kf(Q.of(2), 0)],
      );
      final c = _auto(d).single;
      _expectPts(c, [
        (Q.of(0), -12.0, 'linear'),
        (Q.of(2), 0.0, 'hold'),
        (Q.of(4), 0.0, 'hold'),
      ]);
    });
  });

  group('T5: resolveNestedExportAssetRefs and allowGainAutomation', () {
    test('audio-track nest clip with keyframed gain: refused by default, accepted when allowed', () {
      final d = _proj(
        nestHasGain: true,
        nestKfs: [_kf(Q.of(0), 0), _kf(Q.of(2), -6)],
      );
      expect(() => resolveNestedExportAssetRefs(d), _rejectAuto);
      final leaves = resolveNestedExportAssetRefs(d, allowGainAutomation: true);
      expect(leaves.map((e) => e.assetId), contains('asset-a1'));
      expect(
        leaves.singleWhere((e) => e.assetId == 'asset-a1').isVideo,
        isFalse,
      );
    });
  });
}
