import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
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

Uint8List _solid(List<int> pixel) {
  final out = Uint8List(2 * 2 * 4);
  for (var i = 0; i < out.length; i += 4) {
    out.setRange(i, i + 4, pixel);
  }
  return out;
}

void main() {
  test('T6: two-layer opaque compound fades in as one group over black', () {
    final d = _fixture(opaque: true);
    _effect(
      d,
      'nest-1',
      'opacity',
      keyframes: [_kf('value', Q.of(2), 1.0), _kf('value', Q.of(0), 0.0)],
    );
    final project = ProjectDocument.fromJson(d);
    final hashBefore = project.hash;
    final graph = TimelineVideoGraph(project, allowOffscreenGroupOpacity: true);

    final cases = <(Q, int, List<int>)>[
      (Q.of(0), 0, [0, 0, 0, 255]),
      (Q.of(1), 32768, [0, 0, 128, 255]),
      (Q.of(2), 65536, [0, 0, 255, 255]),
    ];
    for (final (time, opacity, expected) in cases) {
      final layers = graph.sampleLayersAt(time);
      expect(layers, hasLength(2));
      expect(layers[0].isBackground, isTrue);
      expect(layers[0].backgroundRGBA, [1.0, 0.0, 0.0, 1.0]);
      expect(layers[1].isBackground, isFalse);
      expect(layers[1].clipId, 'leaf-1');

      final out = composeNestedRgbaLayerStack(
        width: 2,
        height: 2,
        layerCoverage: false,
        layers: [
          for (final layer in layers)
            NestedRenderedRgbaLayer(
              rgba: _solid(
                layer.isBackground
                    ? [for (final c in layer.backgroundRGBA!) (c * 255).round()]
                    : [0, 0, 255, 255],
              ),
              groupStack: layer.groupStack,
            ),
        ],
      );
      for (final layer in layers) {
        expect(layer.opacityQ16, 65536);
        if (opacity == 65536) {
          expect(layer.groupStack, isEmpty);
        } else {
          expect(layer.groupStack, [
            NestedOpacityGroup(
              groupKey: 'nest-1',
              clipId: 'nest-1',
              opacityQ16: opacity,
            ),
          ]);
        }
      }
      for (var i = 0; i < out.length; i += 4) {
        expect(out.sublist(i, i + 4), expected, reason: 'time $time, byte $i');
      }
    }

    final strict = TimelineVideoGraph(project);
    expect(
      () => strict.sampleLayersAt(Q.of(1)),
      _throwsCode(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED',
      ),
    );
    expect(strict.sampleLayersAt(Q.of(2)), hasLength(2));
    expect(project.hash, hashBefore);
  });
}
