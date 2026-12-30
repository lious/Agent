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

typedef _J = Map<String, dynamic>;

_J _copy(_J d) => jsonDecode(jsonEncode(d)) as _J;

_J _seqSource(String id) => {
  'id': id,
  'kind': 'sequence',
  'streamId': null,
  'version': '1',
};

void _addSequence(
  _J d,
  String id, {
  required List<_J> Function(String trackId) items,
  bool opaque = false,
  int duration = 6,
}) {
  final trackId = 'vt-$id';
  (d['sequences'] as List).add(
    _sequence(
      id: id,
      version: '1',
      duration: Q.of(duration),
      backgroundRGBA: opaque ? [1.0, 0, 0, 1] : [0.0, 0, 0, 0],
      tracks: [
        _track(
          id: trackId,
          sequenceId: id,
          kind: 'video',
          order: 0,
          items: items(trackId),
        ),
      ],
    ),
  );
}

_J _nest(
  String id,
  String trackId,
  String sequenceId, {
  Q? start,
  int duration = 6,
  int rate = 1,
}) => _clip(
  id: id,
  trackId: trackId,
  source: _seqSource(sequenceId),
  start: start ?? Q.of(0),
  duration: Q.of(duration),
  sourceDuration: Q.of(duration * rate),
  rate: Q.of(rate),
);

void _addTrack(_J d, String sequenceId, String trackId, _J item) {
  final seq = (d['sequences'] as List).cast<Map>().singleWhere(
    (s) => s['id'] == sequenceId,
  );
  item['trackId'] = trackId;
  (seq['tracks'] as List).add(
    _track(
      id: trackId,
      sequenceId: sequenceId,
      kind: 'video',
      order: (seq['tracks'] as List).length,
      items: [item],
    ),
  );
}

Map _findClip(_J d, String id) {
  for (final seq in d['sequences'] as List) {
    for (final track in seq['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['id'] == id) return item as Map;
      }
    }
  }
  throw StateError('clip not found: $id');
}

_J _fixture({bool opaque = false}) {
  final d = jsonDecode(_baseDocJson) as _J;
  d['sequences'][0]['duration'] = Q.of(3).toJson();
  _addSequence(
    d,
    'seq-child',
    opaque: opaque,
    items: (t) => [
      _clip(
        id: 'leaf-1',
        trackId: t,
        source: {
          'id': 'asset-v1',
          'kind': 'asset',
          'streamId': 'asset-v1:stream-0',
          'version': '1',
        },
        start: Q.of(0),
        duration: Q.of(6),
      ),
    ],
  );
  (d['sequences'][0]['tracks'][0]['items'] as List).add(
    _nest('nest-1', 'vt-root', 'seq-child', duration: 3),
  );
  return d;
}

_J _kf(String param, Q time, num value) => {
  'id': 'kf-$param-${time.n}-${time.d}',
  'param': param,
  'localTime': time.toJson(),
  'value': value,
  'interpolation': 'linear',
  'easing': null,
};

_J _effect(
  _J d,
  String clipId,
  String type, {
  String? id,
  List<_J> keyframes = const [],
  _J params = const {},
  bool enabled = true,
}) {
  final effectId = id ?? 'fx-$clipId-$type';
  final _J parameters = switch (type) {
    'opacity' => {'value': 1.0, ...params},
    'transform2d' => {...identityTransform2d, ...params},
    'colorBasic' => {...identityColorBasic, ...params},
    _ => {...params},
  };
  final e = <String, dynamic>{
    'enabled': enabled,
    'id': effectId,
    'keyframes': [
      for (final k in keyframes) {...k, 'id': '$effectId-${k['id']}'},
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': parameters,
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': type,
    'version': '1',
  };
  (d['effects'] as List).add(e);
  final clip = _findClip(d, clipId);
  clip['effectIds'] = <String>[
    ...(clip['effectIds'] as List).cast<String>(),
    effectId,
  ];
  return e;
}

List<_J> _fade() => [
  _kf('value', Q.of(0), 0.0),
  _kf('value', Q.of(1), 0.5),
  _kf('value', Q.of(2), 1.0),
];

List<ResolvedNestedVideoLayer> _sample(
  _J d,
  Q time, {
  bool groups = true,
  Map<String, List<int>>? snapshotBytes,
}) => resolveNestedVideoLayersAt(
  ProjectDocument.fromJson(d).toJson(),
  time,
  allowOffscreenGroupOpacity: groups,
  snapshotBytes: snapshotBytes,
);

({Map<String, List<int>> bytes, _J live}) _historical(_J original) {
  final snap = ProjectDocument.fromJson(original);
  final raw = utf8.encode(snap.canonicalJson);
  final hash = rawBytesHash(raw);
  final live = _copy(snap.toJson());
  (live['blobs'] as List).add({
    'bytes': raw.length.toString(),
    'hash': hash,
    'mime': 'application/json',
    'packagePath': 'snapshots/${hash.substring(7)}',
    'role': 'snapshot',
  });
  (live['retainedSources'] as List).add({
    'definitionBlobHash': hash,
    'dependencyBlobHashes': [
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    ],
    'id': 'seq-pinned',
    'kind': 'sequence',
    'version': '1',
  });
  final pinned = (live['sequences'] as List).cast<Map>().singleWhere(
    (s) => s['id'] == 'seq-pinned',
  );
  pinned['version'] = '2';
  // Live inner effects differ from the frozen snapshot.
  for (final e in (live['effects'] as List).cast<Map>()) {
    if (e['owner']['id'] == 'nest-inner') {
      e['keyframes'] = <dynamic>[];
      if (e['type'] == 'opacity') e['parameters'] = {'value': 0.25};
      if (e['type'] == 'transform2d') {
        e['parameters'] = {...identityTransform2d, 'translateX': 99.0};
      }
    }
  }
  return (bytes: {hash: raw}, live: live);
}

void _expectTransform(Map<String, double>? actual, _J expected) {
  final full = <String, num>{
    ...identityTransform2d,
    ...expected.cast<String, num>(),
  };
  expect(actual, isNotNull);
  for (final k in identityTransform2d.keys) {
    expect(actual![k], closeTo(full[k]!.toDouble(), 1e-9), reason: k);
  }
}

_J _deep() {
  final d = _fixture();
  _addSequence(
    d,
    'seq-pinned',
    items: (t) => [_nest('nest-inner', t, 'seq-child')],
  );
  _findClip(d, 'nest-1')['source'] = _seqSource('seq-pinned');
  return d;
}

void main() {
  final unsupported = _throwsCode(
    'UNSUPPORTED_EDIT_TECHNIQUE',
    'NEST_CLIP_EFFECT_UNSUPPORTED',
  );

  group('T1: nested opacity keyframes', () {
    test('single transparent-background layer interpolates directly', () {
      final d = _fixture();
      _effect(d, 'nest-1', 'opacity', keyframes: _fade());
      final times = [Q.of(0), Q.of(1, 2), Q.of(1), Q.of(2)];
      final expected = [0, 16384, 32768, 65536];
      for (var i = 0; i < times.length; i++) {
        final layers = _sample(d, times[i], groups: false);
        expect(layers, hasLength(1));
        expect(layers.single.isBackground, isFalse);
        expect(layers.single.opacityQ16, expected[i]);
        expect(layers.single.groupStack, isEmpty);
      }
      final graph = TimelineVideoGraph(ProjectDocument.fromJson(d));
      expect([
        for (final t in times) graph.sampleLayersAt(t).single.opacityQ16,
      ], expected);
    });

    test(
      'unsorted opacity keyframes match sorted input and respect clip start',
      () {
        final d = _fixture();
        final e = _effect(
          d,
          'nest-1',
          'opacity',
          keyframes: [_kf('value', Q.of(0), 0.0), _kf('value', Q.of(2), 1.0)],
        );
        final times = [Q.of(0), Q.of(1, 2), Q.of(1), Q.of(2), Q.of(5, 2)];
        final sorted = [for (final t in times) _sample(d, t).single.opacityQ16];
        expect(sorted, [0, 16384, 32768, 65536, 65536]);

        e['keyframes'] = (e['keyframes'] as List).reversed.toList();
        final before = jsonEncode(d);
        expect([
          for (final t in times) _sample(d, t).single.opacityQ16,
        ], sorted);
        expect(jsonEncode(d), before);

        // Shift the nested clip: evaluation uses seqTime - clipStart.
        d['sequences'][0]['duration'] = Q.of(4).toJson();
        _findClip(d, 'nest-1')['timelineRange']['start'] = Q.of(1).toJson();
        _findClip(d, 'nest-1')['sourceRange']['start'] = Q.of(2).toJson();
        (d['sequences'][0]['tracks'][0]['items'] as List).insert(
          0,
          _clip(
            id: 'leading',
            trackId: 'vt-root',
            source: {
              'id': 'asset-v1',
              'kind': 'asset',
              'streamId': 'asset-v1:stream-0',
              'version': '1',
            },
            start: Q.of(0),
            duration: Q.of(1),
          ),
        );
        expect(_sample(d, Q.of(1)).single.opacityQ16, 0);
        expect(_sample(d, Q.of(2)).single.opacityQ16, 32768);
      },
    );

    test(
      'multi-layer child creates a group only for frames below full opacity',
      () {
        final d = _fixture(opaque: true);
        _effect(d, 'nest-1', 'opacity', keyframes: _fade());
        for (final entry in {Q.of(0): 0, Q.of(1): 32768}.entries) {
          final layers = _sample(d, entry.key);
          expect(layers, hasLength(2));
          for (final l in layers) {
            expect(l.opacityQ16, 65536);
            expect(l.groupStack, [
              NestedOpacityGroup(
                groupKey: 'nest-1',
                clipId: 'nest-1',
                opacityQ16: entry.value,
              ),
            ]);
          }
        }
        for (final allow in [true, false]) {
          final layers = _sample(d, Q.of(2), groups: allow);
          expect(layers, hasLength(2));
          for (final l in layers) {
            expect(l.opacityQ16, 65536);
            expect(l.groupStack, isEmpty);
          }
        }
        expect(
          () => _sample(d, Q.of(1), groups: false),
          _throwsCode(
            'UNSUPPORTED_EDIT_TECHNIQUE',
            'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED',
          ),
        );
      },
    );
  });

  group('T2: nested transform keyframes', () {
    test(
      'interpolates unsorted transform keyframes and composes with leaf',
      () {
        final d = _fixture();
        final keys = <_J>[
          _kf('translateX', Q.of(0), 0.0),
          _kf('translateY', Q.of(0), 0.0),
          _kf('scaleX', Q.of(0), 1.0),
          _kf('scaleY', Q.of(0), 1.0),
          _kf('translateX', Q.of(2), 100.0),
          _kf('translateY', Q.of(2), 40.0),
          _kf('scaleX', Q.of(2), 0.5),
          _kf('scaleY', Q.of(2), 1.5),
        ];
        final parent = _effect(d, 'nest-1', 'transform2d', keyframes: keys);
        expect(_sample(d, Q.of(0)).single.transform2d, isNull);
        _expectTransform(_sample(d, Q.of(1)).single.transform2d, {
          'translateX': 50.0,
          'translateY': 20.0,
          'scaleX': 0.75,
          'scaleY': 1.25,
        });
        _expectTransform(_sample(d, Q.of(2)).single.transform2d, {
          'translateX': 100.0,
          'translateY': 40.0,
          'scaleX': 0.5,
          'scaleY': 1.5,
        });

        _effect(
          d,
          'leaf-1',
          'transform2d',
          params: {
            'scaleX': 0.5,
            'scaleY': 0.5,
            'anchorX': 0.0,
            'anchorY': 0.0,
          },
        );
        final times = [Q.of(0), Q.of(1, 2), Q.of(1), Q.of(2)];
        final sorted = [
          for (final t in times) _sample(d, t).single.transform2d,
        ];
        _expectTransform(sorted[0], {
          'scaleX': 0.5,
          'scaleY': 0.5,
          'anchorX': 0.0,
          'anchorY': 0.0,
        });
        for (var i = 0; i < times.length; i++) {
          final a = times[i].n.toDouble() / times[i].d.toDouble() / 2;
          final expectedParent = i == 0
              ? null
              : <String, dynamic>{
                  ...identityTransform2d,
                  'translateX': 100.0 * a,
                  'translateY': 40.0 * a,
                  'scaleX': 1.0 - 0.5 * a,
                  'scaleY': 1.0 + 0.5 * a,
                };
          expect(
            sorted[i],
            composeTransform2d(
              expectedParent,
              {
                ...identityTransform2d,
                'scaleX': 0.5,
                'scaleY': 0.5,
                'anchorX': 0.0,
                'anchorY': 0.0,
              },
              canvasWidth: 1920,
              canvasHeight: 1080,
            ),
          );
        }
        parent['keyframes'] = (parent['keyframes'] as List).reversed.toList();
        expect([
          for (final t in times) _sample(d, t).single.transform2d,
        ], sorted);
      },
    );

    test('rejects shear only on frames where rotation meets nonuniform scale', () {
      final d = _fixture();
      _effect(
        d,
        'nest-1',
        'transform2d',
        keyframes: [_kf('scaleX', Q.of(2), 2.0), _kf('scaleX', Q.of(0), 1.0)],
      );
      _effect(d, 'leaf-1', 'transform2d', params: {'rotationDeg': 30.0});
      expect(_sample(d, Q.of(0)).single.transform2d, isNotNull);
      for (final t in [Q.of(1), Q.of(3, 2)]) {
        expect(
          () => _sample(d, t),
          _throwsCode('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSFORM_SHEAR'),
        );
      }
      // Export uses the t=0 baseline rather than rejecting intermediate frames.
      final exported = resolveNestedExportAssetRefs(d).single;
      expect(exported.hasAnimatedParentEffects, isTrue);
      _expectTransform(exported.transform2d, {'rotationDeg': 30.0});
    });
  });

  group('T3: retiming and historical pins', () {
    test('outer 2x speed remaps inner nested keyframes', () {
      final d = _deep();
      final outer = _findClip(d, 'nest-1');
      outer['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      outer['sourceRange']['duration'] = Q.of(6).toJson();
      _effect(
        d,
        'nest-inner',
        'transform2d',
        keyframes: [
          _kf('translateX', Q.of(2), 80.0),
          _kf('translateX', Q.of(0), 0.0),
        ],
      );
      _effect(
        d,
        'nest-inner',
        'opacity',
        keyframes: [
          _kf('value', Q.of(2), 1.0),
          _kf('value', Q.of(1), 0.5),
          _kf('value', Q.of(0), 0.0),
        ],
      );
      final layer = _sample(d, Q.of(1, 2)).single;
      expect(layer.leafLocalTime, Q.of(1));
      expect(layer.opacityQ16, 32768);
      expect(layer.transform2d!['translateX'], closeTo(40.0, 1e-9));
      final graph = TimelineVideoGraph(ProjectDocument.fromJson(d));
      expect(graph.sampleLayersAt(Q.of(1)).single.opacityQ16, 65536);
    });

    test('outer speed curve remaps inner nested keyframes', () {
      final d = _deep();
      (d['requiredFeatures'] as List).add(speedCurveRequiredFeature);
      _effect(
        d,
        'nest-1',
        'studio.fx/speedCurve',
        id: 'fx-speed',
        params: {
          'points': [
            SpeedCurvePoint(Q.of(0), Q.of(2)).toJson(),
            SpeedCurvePoint(Q.of(3), Q.of(2)).toJson(),
          ],
        },
      );
      final outer = _findClip(d, 'nest-1');
      outer['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      outer['sourceRange']['duration'] = Q.of(6).toJson();
      _effect(d, 'nest-inner', 'opacity', keyframes: _fade().reversed.toList());
      final layer = _sample(d, Q.of(1, 2)).single;
      expect(layer.leafLocalTime, Q.of(1));
      expect(layer.opacityQ16, 32768);
    });

    test(
      'historical pin renders frozen keyframes without changing the document',
      () {
        final d = _deep();
        _effect(
          d,
          'nest-inner',
          'transform2d',
          keyframes: [
            _kf('translateX', Q.of(2), 100.0),
            _kf('scaleX', Q.of(2), 0.5),
            _kf('translateX', Q.of(0), 0.0),
            _kf('scaleX', Q.of(0), 1.0),
          ],
        );
        _effect(
          d,
          'nest-inner',
          'opacity',
          keyframes: _fade().reversed.toList(),
        );
        final h = _historical(d);
        final project = ProjectDocument.fromJson(h.live);
        final hashBefore = project.hash;
        final jsonBefore = project.canonicalJson;

        expect(
          () => resolveNestedVideoLayersAt(project.toJson(), Q.of(1)),
          _throwsCode(nestHistoricalPinRenderUnsupported, 'nest-1'),
        );
        final graph = TimelineVideoGraph(project, snapshotBytes: h.bytes);
        final at1 = graph.sampleLayersAt(Q.of(1)).single;
        expect(at1.sourceDocumentJson, isNotNull);
        expect(at1.opacityQ16, 32768);
        expect(at1.transform2d!['translateX'], closeTo(50.0, 1e-9));
        expect(at1.transform2d!['scaleX'], closeTo(0.75, 1e-9));
        expect(graph.sampleLayersAt(Q.of(0)).single.opacityQ16, 0);
        expect(graph.sampleLayersAt(Q.of(2)).single.opacityQ16, 65536);

        final leaf = resolveNestedExportAssetRefs(
          project.toJson(),
          snapshotBytes: h.bytes,
        ).single;
        expect(leaf.hasAnimatedParentEffects, isTrue);
        expect(leaf.hasEffects, isTrue);
        expect(leaf.opacityQ16, 0);
        expect(project.hash, hashBefore);
        expect(project.canonicalJson, jsonBefore);
      },
    );

    test('historical keyframes use the snapshot root frame rate', () {
      final d = _deep();
      d['sequences'][0]['frameRate'] = {'d': 1, 'n': 24};
      _effect(
        d,
        'nest-inner',
        'opacity',
        keyframes: [_kf('value', Q.of(0), 0.0), _kf('value', Q.of(1, 24), 1.0)],
      );
      final h = _historical(d);
      h.live['sequences'][0]['frameRate'] = {'d': 1, 'n': 30};
      final graph = TimelineVideoGraph(
        ProjectDocument.fromJson(h.live),
        snapshotBytes: h.bytes,
      );
      expect(graph.sampleLayersAt(Q.of(1)).single.opacityQ16, 65536);
    });
  });

  group('T4: validation boundaries', () {
    for (final type in ['opacity', 'transform2d']) {
      test(
        'TimelineVideoGraph accepts on-grid and rejects off-grid $type keyframes',
        () {
          final param = type == 'opacity' ? 'value' : 'translateX';
          final end = type == 'opacity' ? 0.5 : 10.0;
          final start = type == 'opacity' ? 1.0 : 0.0;

          final valid = _fixture();
          valid['sequences'][1]['frameRate'] = {'d': 1, 'n': 24};
          _effect(
            valid,
            'nest-1',
            type,
            keyframes: [
              _kf(param, Q.of(1, 30), end),
              _kf(param, Q.of(0), start),
            ],
          );
          final graph = TimelineVideoGraph(ProjectDocument.fromJson(valid));
          expect(graph.sampleLayersAt(Q.of(1)), hasLength(1));

          // 1/24 s aligns with the child sequence but not the root 30 fps grid.
          for (final offGrid in [Q.of(1, 24), Q.of(1, 60)]) {
            final invalid = _copy(valid);
            final key =
                (invalid['effects'] as List).single['keyframes'][0] as Map;
            key['localTime'] = offGrid.toJson();
            final doc = ProjectDocument.fromJson(invalid);
            expect(
              () => TimelineVideoGraph(doc),
              _throwsCode('KEYFRAME_NOT_ON_FRAME'),
            );
            expect(
              () => resolveNestedVideoLayersAt(invalid, Q.of(0)),
              _throwsCode('KEYFRAME_NOT_ON_FRAME'),
            );
            expect(
              () => resolveNestedExportAssetRefs(invalid),
              _throwsCode('KEYFRAME_NOT_ON_FRAME'),
            );
          }

          // Reverse direction: root 24 fps admits 1/24 s and rejects 1/30 s.
          final reverse = _copy(valid);
          reverse['sequences'][0]['frameRate'] = {'d': 1, 'n': 24};
          reverse['sequences'][1]['frameRate'] = {'d': 1, 'n': 30};
          expect(
            () => TimelineVideoGraph(ProjectDocument.fromJson(reverse)),
            _throwsCode('KEYFRAME_NOT_ON_FRAME'),
          );
          (reverse['effects'] as List).single['keyframes'][0]['localTime'] = Q
              .of(1, 24)
              .toJson();
          expect(
            TimelineVideoGraph(ProjectDocument.fromJson(reverse))
                .sampleLayersAt(Q.of(1)),
            hasLength(1),
          );
        },
      );
    }

    test('rejects out-of-range opacity and excessive keyframe counts', () {
      for (final value in [-0.1, 1.1, double.nan, double.infinity]) {
        final d = _fixture();
        _effect(
          d,
          'nest-1',
          'opacity',
          keyframes: [_kf('value', Q.of(0), 0.5)],
        )['keyframes'][0]['value'] = value;
        expect(
          () => resolveNestedVideoLayersAt(d, Q.of(0)),
          _throwsCode('OPACITY_RANGE'),
        );
      }
      final base = _fixture();
      _effect(base, 'nest-1', 'opacity', params: {'value': 1.5});
      expect(
        () => resolveNestedVideoLayersAt(base, Q.of(0)),
        _throwsCode('OPACITY_RANGE'),
      );

      for (final type in ['opacity', 'transform2d']) {
        final param = type == 'opacity' ? 'value' : 'translateX';
        final d = _fixture();
        // At 120 fps, a 3 s clip holds more than 256 on-grid keyframes.
        d['sequences'][0]['frameRate'] = {'d': 1, 'n': 120};
        final e = _effect(
          d,
          'nest-1',
          type,
          keyframes: [
            for (var i = 0; i < 256; i++) _kf(param, Q.of(i, 120), 0.5),
          ],
        );
        expect(() => resolveNestedVideoLayersAt(d, Q.of(0)), returnsNormally);
        (e['keyframes'] as List).add(_kf(param, Q.of(256, 120), 0.5));
        final code = type == 'opacity'
            ? 'OPACITY_KEYFRAME_LIMIT'
            : 'TRANSFORM_KEYFRAME_LIMIT';
        expect(() => resolveNestedVideoLayersAt(d, Q.of(0)), _throwsCode(code));
        expect(() => resolveNestedExportAssetRefs(d), _throwsCode(code));
      }

      final outside = _fixture();
      _effect(
        outside,
        'nest-1',
        'opacity',
        keyframes: [_kf('value', Q.of(4), 0.5)],
      );
      expect(
        () => resolveNestedVideoLayersAt(outside, Q.of(0)),
        _throwsCode('KEYFRAME_OUT_OF_RANGE'),
      );
    });

    test('direct projection rejects duplicate and unsupported effects', () {
      for (final type in ['opacity', 'transform2d']) {
        for (final disabled in [false, true]) {
          final d = _fixture();
          _effect(d, 'nest-1', type, id: 'fx-first');
          _effect(d, 'nest-1', type, id: 'fx-second', enabled: !disabled);
          expect(() => resolveNestedVideoLayersAt(d, Q.of(0)), unsupported);
          expect(() => resolveNestedExportAssetRefs(d), unsupported);
          expect(
            () => validateNestedClipForRender(
              d,
              _findClip(d, 'nest-1'),
              allowSourceCanvasMismatch: false,
              assetsById: {
                for (final a in (d['assets'] as List).cast<Map>())
                  a['id'] as String: a,
              },
              canvas: d['sequences'][0]['canvas'] as Map,
            ),
            unsupported,
          );
        }
      }
      for (final type in ['colorBasic', 'crop', 'mask']) {
        final d = _fixture();
        _effect(d, 'nest-1', type);
        expect(() => resolveNestedVideoLayersAt(d, Q.of(0)), unsupported);
        expect(() => resolveNestedExportAssetRefs(d), unsupported);
      }
    });

    test('disabled effects fall back to full opacity and identity', () {
      final d = _fixture(opaque: true);
      final opacity = _effect(
        d,
        'nest-1',
        'opacity',
        enabled: false,
        keyframes: _fade(),
      );
      final transform = _effect(
        d,
        'leaf-1',
        'transform2d',
        enabled: false,
        keyframes: [_kf('scaleX', Q.of(0), 0.5)],
      );
      // Register the nested transform before opacity, preserving effect order.
      final nested = _effect(
        d,
        'nest-1',
        'transform2d',
        enabled: false,
        keyframes: [_kf('scaleX', Q.of(0), 0.5)],
      );
      _findClip(d, 'nest-1')['effectIds'] = <String>[
        nested['id'] as String,
        opacity['id'] as String,
      ];
      expect(transform['enabled'], isFalse);
      for (final t in [Q.of(0), Q.of(1), Q.of(2)]) {
        for (final l in _sample(d, t, groups: false)) {
          expect(l.opacityQ16, 65536);
          expect(l.transform2d, isNull);
          expect(l.groupStack, isEmpty);
        }
      }
      final leaf = resolveNestedExportAssetRefs(d).single;
      expect(leaf.hasAnimatedParentEffects, isFalse);
      expect(leaf.hasEffects, isFalse);

      // A disabled transform skips validation; disabled opacity does not.
      nested['keyframes'] = [_kf('scaleX', Q.of(1, 60), 0.5)];
      expect(() => resolveNestedVideoLayersAt(d, Q.of(0)), returnsNormally);
      opacity['keyframes'] = [_kf('value', Q.of(1, 60), 0.5)];
      expect(
        () => resolveNestedVideoLayersAt(d, Q.of(0)),
        _throwsCode('KEYFRAME_NOT_ON_FRAME'),
      );
    });
  });

  group('T5: export leaf animation flags and deduplication', () {
    for (final type in ['opacity', 'transform2d']) {
      List<_J> keys() => type == 'opacity'
          ? [_kf('value', Q.of(1), 0.5), _kf('value', Q.of(0), 1.0)]
          : [
              _kf('scaleX', Q.of(1), 0.5),
              _kf('scaleY', Q.of(1), 0.5),
              _kf('scaleX', Q.of(0), 1.0),
              _kf('scaleY', Q.of(0), 1.0),
            ];

      test('$type animation starting at identity marks export leaf', () {
        final plain = resolveNestedExportAssetRefs(_fixture()).single;
        expect(plain.hasAnimatedParentEffects, isFalse);
        expect(plain.hasEffects, isFalse);

        final d = _fixture();
        _effect(d, 'nest-1', type, keyframes: keys());
        final leaf = resolveNestedExportAssetRefs(
          ProjectDocument.fromJson(d).toJson(),
        ).single;
        expect(leaf.opacityQ16, 65536);
        expect(leaf.transform2d, isNull);
        expect(leaf.hasAnimatedParentEffects, isTrue);
        expect(leaf.hasEffects, isTrue);
      });

      test(
        'static then animated $type instances sharing a child are not deduplicated',
        () {
          final d =
              _deep(); // root nest-1 -> seq-pinned -> nest-inner -> seq-child
          _addTrack(
            d,
            'seq-pinned',
            'vt-pinned-2',
            _nest('nest-inner-2', '', 'seq-child'),
          );
          _effect(d, 'nest-inner', type);
          expect(resolveNestedExportAssetRefs(d), hasLength(1));

          _effect(d, 'nest-inner-2', type, keyframes: keys());
          final doc = ProjectDocument.fromJson(d).toJson();
          final leaves = resolveNestedExportAssetRefs(doc);
          expect(leaves, hasLength(2));
          expect(leaves.every((l) => l.leafClipId == 'leaf-1'), isTrue);
          expect(leaves[0].hasAnimatedParentEffects, isFalse);
          expect(leaves[0].hasEffects, isFalse);
          expect(leaves[1].hasAnimatedParentEffects, isTrue);
          expect(leaves[1].hasEffects, isTrue);
          expect(leaves[1].opacityQ16, 65536);
          expect(leaves[1].transform2d, isNull);

          // Animated ancestor propagates to both descendants, which then dedupe.
          _effect(d, 'nest-1', type, keyframes: keys());
          final allAnimated = resolveNestedExportAssetRefs(d);
          expect(allAnimated, hasLength(1));
          expect(allAnimated.single.hasAnimatedParentEffects, isTrue);
        },
      );
    }
  });
}
