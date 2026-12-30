import 'dart:convert';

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
    'contentFingerprint':
        'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    'externalLocator': null,
    'id': 'asset-v-old',
    'kind': 'video',
    'name': 'v-old.mp4',
    'originalBlobHash':
        'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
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
    'contentFingerprint':
        'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    'externalLocator': null,
    'id': 'asset-a-old',
    'kind': 'audio',
    'name': 'a-old.wav',
    'originalBlobHash':
        'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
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
      'hash':
          'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
    {
      'bytes': '91961',
      'hash':
          'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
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
    final childVideoItems =
        ((childV1['tracks'] as List)[0]['items'] as List);
    (childVideoItems.first as Map)['timelineRange']['duration'] =
        Q.of(3).toJson();
    (childVideoItems.first as Map)['sourceRange']['duration'] =
        Q.of(3).toJson();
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
    final vItem = ((liveChild['tracks'] as List)[0]['items'] as List).first
        as Map;
    vItem['source']['id'] = 'asset-v1';
    vItem['source']['streamId'] = 'asset-v1:stream-0';
    vItem['sourceRange']['start'] = Q.of(10).toJson();
    final aItem = ((liveChild['tracks'] as List)[1]['items'] as List).first
        as Map;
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

void main() {
  group('T1: Historical pin rendering (video, audio, export, deleted live seq)', () {
    test('resolves historical v1 snapshot instead of live v2 for video, audio, export', () {
      final fx = _buildHistoricalPinProject();
      final d = fx.project.toJson();

      // Default snapshotBytes == null preserves Step 2 exact error code
      expect(
        () => resolveNestedVideoLayersAt(d, Q.of(1)),
        _throwsCode(nestHistoricalPinRenderUnsupported, 'nest-v'),
      );
      expect(
        () => TimelineVideoGraph(fx.project),
        _throwsCode(nestHistoricalPinRenderUnsupported, 'nest-v'),
      );

      // With snapshotBytes: resolves historical v1 (asset-v-old, sourceStart=2 -> at t=1 => sourceTime=3)
      final graph = TimelineVideoGraph(
        fx.project,
        snapshotBytes: fx.snapshotBytes,
      );
      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.length, 2); // red background + leaf-v-hist
      expect(layers[0].isBackground, isTrue);
      expect(layers[1].assetId, 'asset-v-old');
      expect(layers[1].sourceTime, Q.of(3));
      expect(layers[1].sourceDocumentJson, isNotNull);

      // Audio resolves historical v1 asset-a-old with -6dB gain
      final audio = resolveNestedProgramAudioContributions(
        d,
        includeEmbeddedAudioInProgramAudio: false,
        snapshotBytes: fx.snapshotBytes,
      );
      expect(audio.length, 1);
      expect(audio.single.leafAssetId, 'asset-a-old');
      expect(audio.single.leafSourceStart, Q.of(1));
      expect(audio.single.composedGainDb, closeTo(-6.0, 1e-9));
      expect(audio.single.sourceDocumentJson, isNotNull);

      // Export leaves resolve historical v1
      final leaves = resolveNestedExportAssetRefs(
        d,
        snapshotBytes: fx.snapshotBytes,
      );
      expect(leaves.map((e) => e.assetId).toSet(), {
        'asset-v-old',
        'asset-a-old',
      });
      expect(leaves.every((e) => e.sourceDocumentJson != null), isTrue);
    });

    test('resolves historical pin even when live child sequence was deleted', () {
      final fx = _buildHistoricalPinProject(deleteLiveChildSequence: true);
      final d = fx.project.toJson();

      // snapshotBytes == null still throws REF_NOT_FOUND
      expect(
        () => resolveNestedVideoLayersAt(d, Q.of(1)),
        _throwsCode('REF_NOT_FOUND', 'seq-child'),
      );

      // snapshotBytes != null resolves cleanly from retainedSources
      final layers = resolveNestedVideoLayersAt(
        d,
        Q.of(1),
        snapshotBytes: fx.snapshotBytes,
      );
      expect(layers.last.assetId, 'asset-v-old');
      expect(layers.last.sourceDocumentJson, isNotNull);
    });

    test('isolates snapshot subtree transitions & root gain curves', () {
      // Live transition referencing same clipId as snapshot leaf must NOT falsely reject
      final fxLiveTr = _buildHistoricalPinProject();
      final liveJson = Map<String, dynamic>.from(fxLiveTr.project.toJson());
      liveJson['transitions'] = [
        {
          'after': Q.of(1, 2).toJson(),
          'before': Q.of(1, 2).toJson(),
          'enabled': true,
          'id': 'tr-live-same-id',
          'kind': 'dissolve',
          'leftClipId': 'leaf-v-hist',
          'rightClipId': 'leaf-v-hist',
          'version': '1',
        },
      ];
      // Root _clipAudioGainCurvesByClipId referencing same leaf id must NOT falsely reject snapshot leaf
      liveJson['_clipAudioGainCurvesByClipId'] = {
        'leaf-a-hist': {
          'points': [
            {'t': 0.0, 'gainDb': 0.0},
            {'t': 1.0, 'gainDb': -3.0},
          ],
        },
      };
      final layers = resolveNestedVideoLayersAt(
        liveJson,
        Q.of(1),
        snapshotBytes: fxLiveTr.snapshotBytes,
      );
      expect(layers.last.assetId, 'asset-v-old');
      final audio = resolveNestedProgramAudioContributions(
        liveJson,
        includeEmbeddedAudioInProgramAudio: false,
        snapshotBytes: fxLiveTr.snapshotBytes,
      );
      expect(audio.single.leafAssetId, 'asset-a-old');

      // Transition INSIDE snapshot must still be rejected
      final fxSnapTr = _buildHistoricalPinProject(
        addSnapshotTransitionOnChild: true,
      );
      expect(
        () => resolveNestedVideoLayersAt(
          fxSnapTr.project.toJson(),
          Q.of(1),
          snapshotBytes: fxSnapTr.snapshotBytes,
        ),
        _throwsCode('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED'),
      );
    });
  });

  group('T2: Historical pin snapshot verification errors (open_nested order)', () {
    test('rejects RESOURCE_BYTES_MISSING, RETAINED_CLOSURE_LIMIT, BLOB_HASH_MISMATCH, RETAINED_SNAPSHOT_INVALID, RETAINED_ORIGIN_MISMATCH, SOURCE_VERSION_MISSING', () {
      final fx = _buildHistoricalPinProject();
      final d = fx.project.toJson();

      // 1. RESOURCE_BYTES_MISSING
      expect(
        () => resolveNestedVideoLayersAt(d, Q.of(1), snapshotBytes: const {}),
        _throwsCode('RESOURCE_BYTES_MISSING'),
      );

      // 2. RETAINED_CLOSURE_LIMIT (> 1048576 bytes)
      final oversized = List<int>.filled(1024 * 1024 + 1, 0x20);
      expect(
        () => resolveNestedVideoLayersAt(
          d,
          Q.of(1),
          snapshotBytes: {fx.snapshotHash: oversized},
        ),
        _throwsCode('RETAINED_CLOSURE_LIMIT'),
      );

      // 3. BLOB_HASH_MISMATCH
      expect(
        () => resolveNestedVideoLayersAt(
          d,
          Q.of(1),
          snapshotBytes: {fx.snapshotHash: utf8.encode('{}')},
        ),
        _throwsCode('BLOB_HASH_MISMATCH'),
      );

      // 4. RETAINED_SNAPSHOT_INVALID (bad JSON matching declared hash)
      final badBytes = utf8.encode('{bad json');
      final badHash = rawBytesHash(badBytes);
      final dBadJson = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
      (dBadJson['retainedSources'] as List).first['definitionBlobHash'] =
          badHash;
      expect(
        () => resolveNestedVideoLayersAt(
          dBadJson,
          Q.of(1),
          snapshotBytes: {badHash: badBytes},
        ),
        _throwsCode('RETAINED_SNAPSHOT_INVALID'),
      );

      // 5. RETAINED_ORIGIN_MISMATCH (valid ProjectDocument with different projectId)
      final otherSnap =
          jsonDecode(utf8.decode(fx.snapshotBytes[fx.snapshotHash]!))
              as Map<String, dynamic>;
      otherSnap['projectId'] = 'other-project';
      final otherBytes = utf8.encode(
        ProjectDocument.fromJson(otherSnap).canonicalJson,
      );
      final otherHash = rawBytesHash(otherBytes);
      final dOther = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
      (dOther['retainedSources'] as List).first['definitionBlobHash'] =
          otherHash;
      expect(
        () => resolveNestedVideoLayersAt(
          dOther,
          Q.of(1),
          snapshotBytes: {otherHash: otherBytes},
        ),
        _throwsCode('RETAINED_ORIGIN_MISMATCH'),
      );

      // 6. SOURCE_VERSION_MISSING (snapshot valid origin, but lacks seq-child v1)
      final noChildSnap =
          jsonDecode(utf8.decode(fx.snapshotBytes[fx.snapshotHash]!))
              as Map<String, dynamic>;
      (noChildSnap['sequences'] as List).removeWhere(
        (s) => s['id'] == 'seq-child',
      );
      ((noChildSnap['sequences'][0]['tracks'] as List)[0]['items'] as List)
          .clear();
      ((noChildSnap['sequences'][0]['tracks'] as List)[1]['items'] as List)
          .clear();
      noChildSnap['sequences'][0]['duration'] = Q.of(0).toJson();
      (noChildSnap['effects'] as List).clear();
      final noChildBytes = utf8.encode(
        ProjectDocument.fromJson(noChildSnap).canonicalJson,
      );
      final noChildHash = rawBytesHash(noChildBytes);
      final dMissing = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
      (dMissing['retainedSources'] as List).first['definitionBlobHash'] =
          noChildHash;
      expect(
        () => resolveNestedVideoLayersAt(
          dMissing,
          Q.of(1),
          snapshotBytes: {noChildHash: noChildBytes},
        ),
        _throwsCode('SOURCE_VERSION_MISSING'),
      );
    });
  });

  group('T3: Historical pin when live assets are deleted or mutated', () {
    test('TimelineVideoGraph, sampleLayersAt, audio, and export succeed when live assets deleted', () {
      final fx = _buildHistoricalPinProject(deleteLiveAssets: true);
      final d = fx.project.toJson();

      // Construction validation must use snapshot assetsById, not live assetsById
      final graph = TimelineVideoGraph(
        fx.project,
        snapshotBytes: fx.snapshotBytes,
      );
      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.last.assetId, 'asset-v-old');
      expect(layers.last.sourceDocumentJson, isNotNull);
      final snapAssets = layers.last.sourceDocumentJson!['assets'] as List;
      expect(snapAssets.any((a) => a['id'] == 'asset-v-old'), isTrue);

      final audio = resolveNestedProgramAudioContributions(
        d,
        includeEmbeddedAudioInProgramAudio: false,
        snapshotBytes: fx.snapshotBytes,
      );
      expect(audio.single.leafAssetId, 'asset-a-old');
      expect(audio.single.sourceDocumentJson, isNotNull);

      final leaves = resolveNestedExportAssetRefs(
        d,
        snapshotBytes: fx.snapshotBytes,
      );
      expect(leaves.map((e) => e.assetId).toSet(), {
        'asset-v-old',
        'asset-a-old',
      });
    });

    test('TimelineVideoGraph uses snapshot stream dimensions even if live asset stream mutated', () {
      // Live asset-v-old mutated to 640x360, which would fail allowSourceCanvasMismatch=false if live asset used
      final fx = _buildHistoricalPinProject(mutateLiveAssetStream: true);
      final graph = TimelineVideoGraph(
        fx.project,
        allowSourceCanvasMismatch: false,
        snapshotBytes: fx.snapshotBytes,
      );
      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.last.assetId, 'asset-v-old');
      final snapAsset = (layers.last.sourceDocumentJson!['assets'] as List)
          .cast<Map>()
          .singleWhere((a) => a['id'] == 'asset-v-old');
      expect(snapAsset['name'], 'v-old.mp4');
    });
  });

  group('T4: Offscreen group opacity groupStack & shared sub-sequence isolation', () {
    Map<String, dynamic> buildMultiLayerOpacityDoc({
      required bool twoLevel,
      required bool sharedSubSequence,
      required bool singleLayerChild,
    }) {
      final d = jsonDecode(_baseDocJson) as Map<String, dynamic>;
      if (sharedSubSequence) {
        // Grandchild has 2 layers (opaque red bg + leaf)
        final grand = _sequence(
          id: 'seq-grand',
          version: '1',
          duration: Q.of(4),
          backgroundRGBA: [1, 0, 0, 1],
          tracks: [
            _track(
              id: 'vt-grand',
              sequenceId: 'seq-grand',
              kind: 'video',
              order: 0,
              items: [
                _clip(
                  id: 'leaf-g',
                  trackId: 'vt-grand',
                  source: {
                    'id': 'asset-v1',
                    'kind': 'asset',
                    'streamId': 'asset-v1:stream-0',
                    'version': '1',
                  },
                  start: Q.of(0),
                  duration: Q.of(4),
                ),
              ],
            ),
          ],
        );
        // Shared child ChildC has N_inner at 50% referencing seq-grand
        final childC = _sequence(
          id: 'seq-child-c',
          version: '1',
          duration: Q.of(4),
          backgroundRGBA: [0, 0, 0, 0],
          tracks: [
            _track(
              id: 'vt-child-c',
              sequenceId: 'seq-child-c',
              kind: 'video',
              order: 0,
              items: [
                _clip(
                  id: 'N_inner',
                  trackId: 'vt-child-c',
                  source: {
                    'id': 'seq-grand',
                    'kind': 'sequence',
                    'streamId': null,
                    'version': '1',
                  },
                  start: Q.of(0),
                  duration: Q.of(4),
                  effectIds: ['fx-op-inner'],
                ),
              ],
            ),
          ],
        );
        (d['sequences'] as List).addAll([childC, grand]);
        (d['effects'] as List).add(_opacityEffect('fx-op-inner', 'N_inner', 0.5));
        // Root has two stacked video tracks: N1 (100%) and N2 (100%) both referencing seq-child-c
        ((d['sequences'][0]['tracks'] as List)[0]['items'] as List).add(
          _clip(
            id: 'N1',
            trackId: 'vt-root',
            source: {
              'id': 'seq-child-c',
              'kind': 'sequence',
              'streamId': null,
              'version': '1',
            },
            start: Q.of(0),
            duration: Q.of(4),
          ),
        );
        (d['sequences'][0]['tracks'] as List).add(
          _track(
            id: 'vt-root-2',
            sequenceId: 'seq-root',
            kind: 'video',
            order: 1,
            items: [
              _clip(
                id: 'N2',
                trackId: 'vt-root-2',
                source: {
                  'id': 'seq-child-c',
                  'kind': 'sequence',
                  'streamId': null,
                  'version': '1',
                },
                start: Q.of(0),
                duration: Q.of(4),
              ),
            ],
          ),
        );
        return d;
      }

      if (singleLayerChild) {
        final child = _sequence(
          id: 'seq-single',
          version: '1',
          duration: Q.of(4),
          backgroundRGBA: [0, 0, 0, 0],
          tracks: [
            _track(
              id: 'vt-single',
              sequenceId: 'seq-single',
              kind: 'video',
              order: 0,
              items: [
                _clip(
                  id: 'leaf-single',
                  trackId: 'vt-single',
                  source: {
                    'id': 'asset-v1',
                    'kind': 'asset',
                    'streamId': 'asset-v1:stream-0',
                    'version': '1',
                  },
                  start: Q.of(0),
                  duration: Q.of(4),
                ),
              ],
            ),
          ],
        );
        (d['sequences'] as List).add(child);
        (d['effects'] as List).add(_opacityEffect('fx-op-p', 'nest-single', 0.5));
        ((d['sequences'][0]['tracks'] as List)[0]['items'] as List).add(
          _clip(
            id: 'nest-single',
            trackId: 'vt-root',
            source: {
              'id': 'seq-single',
              'kind': 'sequence',
              'streamId': null,
              'version': '1',
            },
            start: Q.of(0),
            duration: Q.of(4),
            effectIds: ['fx-op-p'],
          ),
        );
        return d;
      }

      final innerSeq = _sequence(
        id: 'seq-inner',
        version: '1',
        duration: Q.of(4),
        backgroundRGBA: [1, 0, 0, 1],
        tracks: [
          _track(
            id: 'vt-inner',
            sequenceId: 'seq-inner',
            kind: 'video',
            order: 0,
            items: [
              _clip(
                id: 'leaf-1',
                trackId: 'vt-inner',
                source: {
                  'id': 'asset-v1',
                  'kind': 'asset',
                  'streamId': 'asset-v1:stream-0',
                  'version': '1',
                },
                start: Q.of(0),
                duration: Q.of(4),
              ),
            ],
          ),
        ],
      );
      if (!twoLevel) {
        (d['sequences'] as List).add(innerSeq);
        (d['effects'] as List).add(_opacityEffect('fx-op-outer', 'nest-outer', 0.5));
        ((d['sequences'][0]['tracks'] as List)[0]['items'] as List).add(
          _clip(
            id: 'nest-outer',
            trackId: 'vt-root',
            source: {
              'id': 'seq-inner',
              'kind': 'sequence',
              'streamId': null,
              'version': '1',
            },
            start: Q.of(0),
            duration: Q.of(4),
            effectIds: ['fx-op-outer'],
          ),
        );
        return d;
      }

      final midSeq = _sequence(
        id: 'seq-mid',
        version: '1',
        duration: Q.of(4),
        backgroundRGBA: [0, 0, 0, 0],
        tracks: [
          _track(
            id: 'vt-mid',
            sequenceId: 'seq-mid',
            kind: 'video',
            order: 0,
            items: [
              _clip(
                id: 'nest-inner',
                trackId: 'vt-mid',
                source: {
                  'id': 'seq-inner',
                  'kind': 'sequence',
                  'streamId': null,
                  'version': '1',
                },
                start: Q.of(0),
                duration: Q.of(4),
                effectIds: ['fx-op-inner'],
              ),
            ],
          ),
        ],
      );
      (d['sequences'] as List).addAll([midSeq, innerSeq]);
      (d['effects'] as List).addAll([
        _opacityEffect('fx-op-outer', 'nest-outer', 0.5),
        _opacityEffect('fx-op-inner', 'nest-inner', 0.5),
      ]);
      ((d['sequences'][0]['tracks'] as List)[0]['items'] as List).add(
        _clip(
          id: 'nest-outer',
          trackId: 'vt-root',
          source: {
            'id': 'seq-mid',
            'kind': 'sequence',
            'streamId': null,
            'version': '1',
          },
          start: Q.of(0),
          duration: Q.of(4),
          effectIds: ['fx-op-outer'],
        ),
      );
      return d;
    }

    test('allowOffscreenGroupOpacity=false keeps refusal; true emits groupStack without per-layer multiplication', () {
      final d = buildMultiLayerOpacityDoc(
        twoLevel: false,
        sharedSubSequence: false,
        singleLayerChild: false,
      );
      expect(
        () => resolveNestedVideoLayersAt(d, Q.of(1)),
        _throwsCode(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED',
        ),
      );

      final layers = resolveNestedVideoLayersAt(
        d,
        Q.of(1),
        allowOffscreenGroupOpacity: true,
      );
      expect(layers.length, 2);
      for (final l in layers) {
        expect(l.opacityQ16, 65536);
        expect(l.groupStack, const [
          NestedOpacityGroup(
            groupKey: 'nest-outer',
            clipId: 'nest-outer',
            opacityQ16: 32768,
          ),
        ]);
      }
    });

    test('2-level nested opacity emits ordered outer->inner groupKey stack', () {
      final d = buildMultiLayerOpacityDoc(
        twoLevel: true,
        sharedSubSequence: false,
        singleLayerChild: false,
      );
      final layers = resolveNestedVideoLayersAt(
        d,
        Q.of(1),
        allowOffscreenGroupOpacity: true,
      );
      expect(layers.length, 2);
      for (final l in layers) {
        expect(l.opacityQ16, 65536);
        expect(l.groupStack, const [
          NestedOpacityGroup(
            groupKey: 'nest-outer',
            clipId: 'nest-outer',
            opacityQ16: 32768,
          ),
          NestedOpacityGroup(
            groupKey: 'nest-outer/nest-inner',
            clipId: 'nest-inner',
            opacityQ16: 32768,
          ),
        ]);
      }
    });

    test('shared sub-sequence instances N1 and N2 emit distinct groupKeys N1/N_inner vs N2/N_inner', () {
      final d = buildMultiLayerOpacityDoc(
        twoLevel: false,
        sharedSubSequence: true,
        singleLayerChild: false,
      );
      final layers = resolveNestedVideoLayersAt(
        d,
        Q.of(1),
        allowOffscreenGroupOpacity: true,
      );
      expect(layers.length, 4);
      expect(layers[0].groupStack.single.groupKey, 'N1/N_inner');
      expect(layers[1].groupStack.single.groupKey, 'N1/N_inner');
      expect(layers[2].groupStack.single.groupKey, 'N2/N_inner');
      expect(layers[3].groupStack.single.groupKey, 'N2/N_inner');
      expect(
        layers[0].groupStack.single,
        isNot(equals(layers[2].groupStack.single)),
      );
    });

    test('single-layer child sequence keeps direct multiplication and empty groupStack', () {
      final d = buildMultiLayerOpacityDoc(
        twoLevel: false,
        sharedSubSequence: false,
        singleLayerChild: true,
      );
      final layers = resolveNestedVideoLayersAt(
        d,
        Q.of(1),
        allowOffscreenGroupOpacity: true,
      );
      expect(layers.length, 1);
      expect(layers.single.opacityQ16, 32768);
      expect(layers.single.groupStack, isEmpty);
    });
  });

  group('T5: Historical pin + offscreen group opacity + speedCurve + zero writeback', () {
    test('combines all three and keeps ProjectDocument hash unchanged', () {
      final fx = _buildHistoricalPinProject(
        parentOpacity: 0.5,
        addSpeedCurveOnParent: true,
      );
      final hashBefore = fx.project.hash;
      final graph = TimelineVideoGraph(
        fx.project,
        snapshotBytes: fx.snapshotBytes,
        allowOffscreenGroupOpacity: true,
      );
      final layers = graph.sampleLayersAt(Q.of(2));
      expect(layers.length, 2);
      expect(layers[0].isBackground, isTrue);
      expect(layers[1].assetId, 'asset-v-old');
      expect(layers[1].sourceDocumentJson, isNotNull);
      for (final l in layers) {
        expect(l.opacityQ16, 65536);
        expect(l.groupStack, const [
          NestedOpacityGroup(
            groupKey: 'nest-v',
            clipId: 'nest-v',
            opacityQ16: 32768,
          ),
        ]);
      }
      // Speed curve on parent (1.0 -> 2.0 over 4s, at t=2s): integral = 2.5s;
      // child leaf starts at sourceStart=2 -> sourceTime = 2 + 2.5 = 4.5s
      expect(layers[1].sourceTime, Q.of(9, 2));
      expect(fx.project.hash, hashBefore);
    });
  });
}
