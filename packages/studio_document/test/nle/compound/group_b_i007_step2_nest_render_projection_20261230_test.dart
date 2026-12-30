import 'dart:convert';
import 'dart:math' as math;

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

const _baseProjectJson = r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-v1","kind":"video","name":"v1.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"60"},"height":1080,"id":"asset-v1:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":1920}],"version":"1"},{"contentFingerprint":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-a1","kind":"audio","name":"a1.wav","originalBlobHash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":"stereo","channels":2,"codec":"pcm_s16le","color":null,"duration":{"d":1,"n":"60"},"height":null,"id":"asset-a1:stream-0","nominalFrameRate":null,"pixelFormat":null,"profile":null,"rotationDeg":0,"sampleRate":48000,"startPTS":"0","timeBase":{"d":48000,"n":"1"},"type":"audio","variableFrameRate":false,"width":null}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"},{"bytes":"91961","hash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["asset-v1","asset-a1"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"rights-1","kind":"license","providerTermsRef":null,"statement":"test","territories":[],"verified":false}],"rootSequenceId":"seq-root","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":1080,"pixelAspect":{"d":1,"n":"1"},"width":1920},"duration":{"d":1,"n":"10"},"frameRate":{"d":1,"n":30},"id":"seq-root","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"vt-root","items":[],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"Step2 Test","transitions":[]}''';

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
  'timelineRange': {
    'start': start.toJson(),
    'duration': duration.toJson(),
  },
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

Map<String, dynamic> _singleCompoundProject({
  Q? nestRate,
  Q? nestSrcStart,
  Q? nestDur,
  Q? leafStart,
  Q? leafDur,
  List<num> childBg = const [0, 0, 0, 1],
}) {
  final d = _cloneBase();
  final rate = nestRate ?? Q.of(1);
  final nDur = nestDur ?? Q.of(4);
  final nSrcStart = nestSrcStart ?? Q.of(0);
  final childTrack = _mkTrack(
    id: 'vt-child',
    sequenceId: 'seq-child',
    kind: 'video',
    items: [
      _mkClip(
        id: 'leaf-v1',
        trackId: 'vt-child',
        start: leafStart ?? Q.of(0),
        duration: leafDur ?? Q.of(4),
        sourceKind: 'asset',
        sourceId: 'asset-v1',
        streamId: 'asset-v1:stream-0',
      ),
    ],
  );
  final childSeq = _mkSequence(
    id: 'seq-child',
    duration: Q.of(6),
    tracks: [childTrack],
    backgroundRGBA: childBg,
  );
  final rootTrack = (d['sequences'][0]['tracks'] as List).first as Map;
  rootTrack['items'] = [
    _mkClip(
      id: 'nest-1',
      trackId: 'vt-root',
      start: Q.of(0),
      duration: nDur,
      sourceKind: 'sequence',
      sourceId: 'seq-child',
      sourceStart: nSrcStart,
      sourceDuration: nDur * rate,
      timeMap: {'kind': 'linear', 'rate': rate.toJson()},
    ),
  ];
  (d['sequences'] as List).add(childSeq);
  return d;
}

({double x, double y}) _applyTransform2dPx(
  Map<String, double> t,
  double x,
  double y,
  double w,
  double h,
) {
  final ax = t['anchorX']! * w;
  final ay = t['anchorY']! * h;
  final rad = t['rotationDeg']! * math.pi / 180.0;
  final cosA = math.cos(rad);
  final sinA = math.sin(rad);
  final sx = t['scaleX']!;
  final sy = t['scaleY']!;
  final dx = (x - ax) * sx;
  final dy = (y - ay) * sy;
  return (
    x: cosA * dx - sinA * dy + ax + t['translateX']!,
    y: sinA * dx + cosA * dy + ay + t['translateY']!,
  );
}



Map<String, dynamic> _mkGap({
  required String id,
  required String trackId,
  required Q start,
  required Q duration,
}) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': false,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': id,
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': {
    'id': 'asset-v1',
    'kind': 'asset',
    'streamId': 'asset-v1:stream-0',
    'version': '1',
  },
  'sourceRange': {
    'start': Q.of(0).toJson(),
    'duration': duration.toJson(),
  },
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': {
    'start': start.toJson(),
    'duration': duration.toJson(),
  },
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _syncDurations(Map<String, dynamic> d) {
  for (final rawSeq in d['sequences'] as List) {
    final seq = rawSeq as Map;
    var maxEnd = Q.of(0);
    for (final rawTrack in seq['tracks'] as List) {
      for (final rawItem in (rawTrack as Map)['items'] as List) {
        final r = (rawItem as Map)['timelineRange'] as Map;
        final end = Q.fromJson(Map<String, dynamic>.from(r['start'] as Map)) +
            Q.fromJson(Map<String, dynamic>.from(r['duration'] as Map));
        if (end > maxEnd) maxEnd = end;
      }
    }
    seq['duration'] = maxEnd.toJson();
  }
  return d;
}

void main() {
  group('T1: Single-layer online compound video sampling, background & zero regression', () {
    test('single-layer compound passes TimelineVideoGraph, sampleFrame and sampleLayersAt', () {
      final d = _singleCompoundProject(childBg: const [0.2, 0.4, 0.6, 1]);
      final doc = ProjectDocument.fromJson(_syncDurations(d));
      final graph = TimelineVideoGraph(doc);

      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.length, 2);
      expect(layers[0].isBackground, isTrue);
      expect(layers[0].isGap, isFalse);
      expect(layers[0].backgroundRGBA, [0.2, 0.4, 0.6, 1.0]);
      expect(layers[1].isBackground, isFalse);
      expect(layers[1].clipId, 'leaf-v1');
      expect(layers[1].assetId, 'asset-v1');
      expect(layers[1].sourceTime, Q.of(1));
      expect(layers[1].leafLocalTime, Q.of(1));
      expect(layers[1].isNestedResolved, isTrue);

      final frame = graph.sampleFrame(Q.of(1));
      expect(frame.clipId, 'leaf-v1');
      expect(frame.assetId, 'asset-v1');
      expect(frame.isGap, isFalse);
      expect(frame.isNestedResolved, isTrue);
    });

    test('child gap with opaque backgroundRGBA yields isBackground == true && isGap == false', () {
      final d = _singleCompoundProject(
        leafStart: Q.of(2),
        leafDur: Q.of(2),
        childBg: const [1, 0, 0, 1],
      );
      (((d['sequences'][1]['tracks'] as List).first as Map)['items'] as List)
          .insert(0, _mkGap(id: 'gap-child', trackId: 'vt-child', start: Q.of(0), duration: Q.of(2)));
      final doc = ProjectDocument.fromJson(_syncDurations(d));
      final graph = TimelineVideoGraph(doc);

      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.length, 1);
      expect(layers.single.isBackground, isTrue);
      expect(layers.single.isGap, isFalse);
      expect(layers.single.assetId, isNull);

      final pt = graph.sampleFrame(Q.of(1));
      expect(pt.isBackground, isTrue);
      expect(pt.isGap, isFalse);
    });

    test('non-nested project outputs identical point via sampleFrame and sampleLayersAt', () {
      final d = _cloneBase();
      ((d['sequences'][0]['tracks'] as List).first as Map)['items'] = [
        _mkGap(id: 'gap-root', trackId: 'vt-root', start: Q.of(0), duration: Q.of(1)),
        _mkClip(
          id: 'plain-1',
          trackId: 'vt-root',
          start: Q.of(1),
          duration: Q.of(3),
          sourceKind: 'asset',
          sourceId: 'asset-v1',
          streamId: 'asset-v1:stream-0',
        ),
      ];
      final graph = TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(d)));
      final p = graph.sampleFrame(Q.of(2));
      final layers = graph.sampleLayersAt(Q.of(2));
      expect(layers.length, 1);
      expect(layers.single.clipId, p.clipId);
      expect(layers.single.assetId, p.assetId);
      expect(layers.single.sourceTime, p.sourceTime);
      expect(layers.single.isNestedResolved, isFalse);
      expect(graph.sampleLayersAt(Q.of(0)), isEmpty);
    });
  });

  group('T2: A->B->C multi-level nesting, shared child sequence & zero writeback', () {
    test('3-level nesting and shared child sequence resolve leaf without false NEST_CYCLE and zero writeback', () {
      final d = _cloneBase();
      final seqC = _mkSequence(
        id: 'seq-c',
        duration: Q.of(4),
        backgroundRGBA: const [0, 0, 0, 0],
        tracks: [
          _mkTrack(
            id: 'vt-c',
            sequenceId: 'seq-c',
            kind: 'video',
            items: [
              _mkClip(
                id: 'leaf-c',
                trackId: 'vt-c',
                start: Q.of(0),
                duration: Q.of(4),
                sourceKind: 'asset',
                sourceId: 'asset-v1',
                streamId: 'asset-v1:stream-0',
                sourceStart: Q.of(1),
              ),
            ],
          ),
        ],
      );
      final seqB = _mkSequence(
        id: 'seq-b',
        duration: Q.of(4),
        backgroundRGBA: const [0, 0, 0, 0],
        tracks: [
          _mkTrack(
            id: 'vt-b',
            sequenceId: 'seq-b',
            kind: 'video',
            items: [
              _mkClip(
                id: 'nest-bc',
                trackId: 'vt-b',
                start: Q.of(0),
                duration: Q.of(4),
                sourceKind: 'sequence',
                sourceId: 'seq-c',
              ),
            ],
          ),
        ],
      );
      ((d['sequences'][0]['tracks'] as List).first as Map)['items'] = [
        _mkClip(
          id: 'nest-ab',
          trackId: 'vt-root',
          start: Q.of(0),
          duration: Q.of(4),
          sourceKind: 'sequence',
          sourceId: 'seq-b',
        ),
        _mkClip(
          id: 'nest-ac',
          trackId: 'vt-root',
          start: Q.of(4),
          duration: Q.of(4),
          sourceKind: 'sequence',
          sourceId: 'seq-c',
        ),
      ];
      (d['sequences'] as List).addAll([seqB, seqC]);

      final doc = ProjectDocument.fromJson(_syncDurations(d));
      final hashBefore = doc.hash;
      final graph = TimelineVideoGraph(doc);

      final at1 = graph.sampleLayersAt(Q.of(1));
      expect(at1.length, 1);
      expect(at1.single.clipId, 'leaf-c');
      expect(at1.single.sourceTime, Q.of(2));
      expect(at1.single.pathClipIds, ['nest-ab', 'nest-bc', 'leaf-c']);

      final at5 = graph.sampleLayersAt(Q.of(5));
      expect(at5.length, 1);
      expect(at5.single.clipId, 'leaf-c');
      expect(at5.single.sourceTime, Q.of(2));
      expect(at5.single.pathClipIds, ['nest-ac', 'leaf-c']);

      expect(doc.hash, hashBefore);
    });
  });

  group('T3: Retime 2x/0.5x, trim, composeTransform2d pixel anchor, shear & effect boundaries', () {
    test('2x/0.5x and sourceRange.start > 0 match flattened timeline', () {
      final d = _singleCompoundProject(
        nestRate: Q.of(2),
        nestSrcStart: Q.of(1),
        nestDur: Q.of(2),
        leafStart: Q.of(0),
        leafDur: Q.of(6),
        childBg: const [0, 0, 0, 0],
      );
      final graph = TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(d)));
      final layer = graph.sampleLayersAt(Q.of(1)).single;
      expect(layer.sourceTime, Q.of(3));
      expect(layer.leafLocalTime, Q.of(3));
    });

    test('composeTransform2d preserves 1920x1080 center (960, 540) with anchor=(0.5, 0.5)', () {
      final parent = <String, dynamic>{
        'translateX': 0.0,
        'translateY': 0.0,
        'scaleX': 2.0,
        'scaleY': 2.0,
        'rotationDeg': 30.0,
        'anchorX': 0.5,
        'anchorY': 0.5,
      };
      final child = <String, dynamic>{
        'translateX': 0.0,
        'translateY': 0.0,
        'scaleX': 0.5,
        'scaleY': 0.5,
        'rotationDeg': 60.0,
        'anchorX': 0.5,
        'anchorY': 0.5,
      };
      final composed = composeTransform2d(
        parent,
        child,
        canvasWidth: 1920.0,
        canvasHeight: 1080.0,
      )!;
      expect(() => validateTransform2d(Map<String, dynamic>.from(composed)), returnsNormally);
      expect(composed['anchorX'], 0.0);
      expect(composed['anchorY'], 0.0);
      final mappedCenter = _applyTransform2dPx(composed, 960.0, 540.0, 1920.0, 1080.0);
      expect(mappedCenter.x, closeTo(960.0, 1e-6));
      expect(mappedCenter.y, closeTo(540.0, 1e-6));
    });

    test('non-uniform parent scale + non-90 deg child rotation rejects NEST_TRANSFORM_SHEAR', () {
      final parent = <String, dynamic>{
        'translateX': 0.0,
        'translateY': 0.0,
        'scaleX': 2.0,
        'scaleY': 1.0,
        'rotationDeg': 0.0,
        'anchorX': 0.5,
        'anchorY': 0.5,
      };
      final child = <String, dynamic>{
        'translateX': 0.0,
        'translateY': 0.0,
        'scaleX': 1.0,
        'scaleY': 1.0,
        'rotationDeg': 45.0,
        'anchorX': 0.5,
        'anchorY': 0.5,
      };
      expect(
        () => composeTransform2d(
          parent,
          child,
          canvasWidth: 1920.0,
          canvasHeight: 1080.0,
        ),
        _throwsCode('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSFORM_SHEAR'),
      );
    });

    test('parent opacity < 1 over multi-layer child (opaque bg + leaf) rejects NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED', () {
      final d = _singleCompoundProject(childBg: const [0, 0, 0, 1]);
      (d['effects'] as List).add(
        _mkEffect(
          id: 'fx-op',
          ownerKind: 'clip',
          ownerId: 'nest-1',
          type: 'opacity',
          parameters: {'value': 0.5},
        ),
      );
      (((d['sequences'][0]['tracks'] as List).first as Map)['items'] as List)
          .first['effectIds'] = ['fx-op'];
      final graph = TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(d)));
      expect(
        () => graph.sampleLayersAt(Q.of(1)),
        _throwsCode(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED',
        ),
      );
    });

    test('video nest clip allows studio.fx/speedCurve and rejects raster/colorBasic', () {
      final dCurve = _singleCompoundProject(childBg: const [0, 0, 0, 0]);
      (dCurve['effects'] as List).add(
        _mkEffect(
          id: 'fx-sc',
          ownerKind: 'clip',
          ownerId: 'nest-1',
          type: 'studio.fx/speedCurve',
          parameters: {
            'points': [
              SpeedCurvePoint(Q.of(0), Q.of(1)).toJson(),
              SpeedCurvePoint(Q.of(4), Q.of(1)).toJson(),
            ],
          },
        ),
      );
      (((dCurve['sequences'][0]['tracks'] as List).first as Map)['items'] as List)
          .first['effectIds'] = ['fx-sc'];
      dCurve['requiredFeatures'] = [speedCurveRequiredFeature];
      expect(() => TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(dCurve))), returnsNormally);

      final dRaster = _singleCompoundProject(childBg: const [0, 0, 0, 0]);
      (dRaster['effects'] as List).add(
        _mkEffect(
          id: 'fx-cb',
          ownerKind: 'clip',
          ownerId: 'nest-1',
          type: 'colorBasic',
          parameters: {'exposureStops': 0.5, 'contrast': 1.0, 'saturation': 1.0},
        ),
      );
      (((dRaster['sequences'][0]['tracks'] as List).first as Map)['items'] as List)
          .first['effectIds'] = ['fx-cb'];
      expect(
        () => TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(dRaster))),
        _throwsCode('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_CLIP_EFFECT_UNSUPPORTED'),
      );
    });
  });

  group('T4: Video speedCurve cross-layer composition', () {
    test('parent speedCurve * child const 2x matches analytical sourceTime', () {
      final d = _singleCompoundProject(childBg: const [0, 0, 0, 0]);
      (d['effects'] as List).add(
        _mkEffect(
          id: 'fx-sc-parent',
          ownerKind: 'clip',
          ownerId: 'nest-1',
          type: 'studio.fx/speedCurve',
          parameters: {
            'points': [
              SpeedCurvePoint(Q.of(0), Q.of(1, 2)).toJson(),
              SpeedCurvePoint(Q.of(4), Q.of(3, 2)).toJson(),
            ],
          },
        ),
      );
      (((d['sequences'][0]['tracks'] as List).first as Map)['items'] as List)
          .first['effectIds'] = ['fx-sc-parent'];
      d['requiredFeatures'] = [speedCurveRequiredFeature];
      final leaf = (((d['sequences'][1]['tracks'] as List).first as Map)['items'] as List).first as Map;
      leaf['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      leaf['sourceRange']['duration'] = Q.of(8).toJson();

      final graph = TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(d)));
      final layer = graph.sampleLayersAt(Q.of(2)).single;
      expect(layer.leafLocalTime, Q.of(3, 2));
      expect(layer.sourceTime, Q.of(3));
    });
  });

  group('T5: Program audio cross-layer expansion, gain accumulation & nonlinear reject', () {
    test('nested audio expands leaf segments with root trackId/busId, clamped gainDb & linear rate', () {
      final d = _cloneBase();
      final childAudioTrack = _mkTrack(
        id: 'at-child',
        sequenceId: 'seq-child',
        kind: 'audio',
        busId: 'bus-master',
        items: [
          _mkClip(
            id: 'leaf-a1',
            trackId: 'at-child',
            start: Q.of(0),
            duration: Q.of(4),
            sourceKind: 'asset',
            sourceId: 'asset-a1',
            streamId: 'asset-a1:stream-0',
            effectIds: ['fx-gain-child'],
          ),
        ],
      );
      (d['sequences'] as List).add(
        _mkSequence(
          id: 'seq-child',
          duration: Q.of(4),
          tracks: [childAudioTrack],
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
              start: Q.of(1),
              duration: Q.of(2),
              sourceKind: 'sequence',
              sourceId: 'seq-child',
              sourceStart: Q.of(0),
              sourceDuration: Q.of(4),
              timeMap: {'kind': 'linear', 'rate': Q.of(2).toJson()},
              effectIds: ['fx-gain-parent'],
            ),
          ],
        ),
      );
      (d['effects'] as List).addAll([
        _mkEffect(
          id: 'fx-gain-parent',
          ownerKind: 'clip',
          ownerId: 'nest-a1',
          type: 'gain',
          parameters: {'gainDb': 8.0},
        ),
        _mkEffect(
          id: 'fx-gain-child',
          ownerKind: 'clip',
          ownerId: 'leaf-a1',
          type: 'gain',
          parameters: {'gainDb': 9.0},
        ),
      ]);

      final contribs = resolveNestedProgramAudioContributions(
        d,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(contribs.length, 1);
      final c = contribs.single;
      expect(c.isNested, isTrue);
      expect(c.rootTrackId, 'at-root');
      expect(c.busId, 'bus-master');
      expect(c.leafAssetId, 'asset-a1');
      expect(c.rootStart, Q.of(1));
      expect(c.rootDuration, Q.of(2));
      expect(c.leafSourceStart, Q.of(0));
      expect(c.leafSourceDuration, Q.of(4));
      expect(c.effectiveRate, Q.of(2));
      expect(c.composedGainDb, 12.0);

      final fields = nestedAudioSegmentFields(d, c);
      expect(fields['gainDb'], 12.0);
      expect(fields['timeMap'], {'kind': 'linear', 'rate': Q.of(2).toJson()});
    });

    test('nested audio with gain automation rejects NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED', () {
      final d = _cloneBase();
      final childAudioTrack = _mkTrack(
        id: 'at-child',
        sequenceId: 'seq-child',
        kind: 'audio',
        busId: 'bus-master',
        items: [
          _mkClip(
            id: 'leaf-a1',
            trackId: 'at-child',
            start: Q.of(0),
            duration: Q.of(4),
            sourceKind: 'asset',
            sourceId: 'asset-a1',
            streamId: 'asset-a1:stream-0',
            effectIds: ['fx-gain-auto'],
          ),
        ],
      );
      (d['sequences'] as List).add(
        _mkSequence(
          id: 'seq-child',
          duration: Q.of(4),
          tracks: [childAudioTrack],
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
              start: Q.of(0),
              duration: Q.of(4),
              sourceKind: 'sequence',
              sourceId: 'seq-child',
            ),
          ],
        ),
      );
      (d['effects'] as List).add(
        _mkEffect(
          id: 'fx-gain-auto',
          ownerKind: 'clip',
          ownerId: 'leaf-a1',
          type: 'gain',
          parameters: {'gainDb': 0.0},
          keyframes: [
            {
              'id': 'kf-1',
              'param': 'gainDb',
              'localTime': Q.of(0).toJson(),
              'value': -6.0,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
        ),
      );

      expect(
        () => resolveNestedProgramAudioContributions(
          d,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        _throwsCode(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
        ),
      );
    });
  });

  group('T6: Multi-video-track split & multi-track child stacking', () {
    test('projectJsonWithSingleVideoTrack keeps child sequence intact with zero DUPLICATE_ID and preserves child transitions', () {
      final d = _singleCompoundProject();
      final rootSeq = d['sequences'][0] as Map;
      final vt2 = _mkTrack(
        id: 'vt-root-2',
        sequenceId: 'seq-root',
        kind: 'video',
        order: 1,
        items: [
          _mkClip(
            id: 'top-v1',
            trackId: 'vt-root-2',
            start: Q.of(0),
            duration: Q.of(2),
            sourceKind: 'asset',
            sourceId: 'asset-v1',
            streamId: 'asset-v1:stream-0',
          ),
        ],
      );
      (rootSeq['tracks'] as List).add(vt2);
      d['requiredFeatures'] = [pushTransitionRequiredFeature];
      (d['effects'] as List).add(
        _mkEffect(
          id: 'fx-child-push',
          ownerKind: 'sequence',
          ownerId: 'seq-child',
          type: 'studio.fx/pushTransition',
          parameters: {
            'trackId': 'vt-child',
            'leftClipId': 'leaf-v1',
            'rightClipId': 'leaf-v1',
            'cut': Q.of(2).toJson(),
            'before': Q.of(1, 2).toJson(),
            'after': Q.of(1, 2).toJson(),
            'direction': 'left',
          },
        ),
      );

      _syncDurations(d);
      final single0 = projectJsonWithSingleVideoTrack(
        projectJson: d,
        videoTrack: Map<String, dynamic>.from((rootSeq['tracks'] as List).first as Map),
      );
      final parsed = ProjectDocument.fromJson(single0);
      expect(
        (parsed.toJson()['effects'] as List).any((e) => (e as Map)['id'] == 'fx-child-push'),
        isTrue,
      );
      expect(
        () => resolveNestedVideoLayersAt(parsed.toJson(), Q.of(1)),
        _throwsCode('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED'),
      );
    });

    test('child sequence with 2 video tracks yields [bg, track0 leaf, track1 leaf] bottom-to-top', () {
      final d = _singleCompoundProject(childBg: const [0, 0, 0, 1]);
      final childSeq = d['sequences'][1] as Map;
      (childSeq['tracks'] as List).add(
        _mkTrack(
          id: 'vt-child-2',
          sequenceId: 'seq-child',
          kind: 'video',
          order: 1,
          items: [
            _mkClip(
              id: 'leaf-v2',
              trackId: 'vt-child-2',
              start: Q.of(0),
              duration: Q.of(4),
              sourceKind: 'asset',
              sourceId: 'asset-v1',
              streamId: 'asset-v1:stream-0',
            ),
          ],
        ),
      );
      final graph = TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(d)));
      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.length, 3);
      expect(layers[0].isBackground, isTrue);
      expect(layers[1].clipId, 'leaf-v1');
      expect(layers[2].clipId, 'leaf-v2');
    });
  });

  group('T7: Historical pin, cycle, depth > 8, transitions, captions & adoptPreservedResources', () {
    test('historical pin throws NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED', () {
      final d = _singleCompoundProject();
      (d['sequences'][1] as Map)['version'] = '2';
      (d['retainedSources'] as List).add({
        'kind': 'sequence',
        'id': 'seq-child',
        'version': '1',
        'definitionBlobHash': 'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'dependencyBlobHashes': <String>[],
      });
      expect(
        () => TimelineVideoGraph(ProjectDocument.fromJson(_syncDurations(d))),
        _throwsCode(nestHistoricalPinRenderUnsupported, 'nest-1'),
      );
    });

    test('cycle throws NEST_CYCLE and depth > 8 throws NEST_DEPTH', () {
      final dCycle = _singleCompoundProject();
      final childItems = (((dCycle['sequences'][1]['tracks'] as List).first as Map)['items'] as List);
      childItems[0] = _mkClip(
        id: 'self-nest',
        trackId: 'vt-child',
        start: Q.of(0),
        duration: Q.of(4),
        sourceKind: 'sequence',
        sourceId: 'seq-child',
      );
      expect(
        () => resolveNestedVideoLayersAt(dCycle, Q.of(1)),
        _throwsCode(nestCycle),
      );

      final dDepth = _cloneBase();
      ((dDepth['sequences'][0]['tracks'] as List).first as Map)['items'] = [
        _mkClip(
          id: 'n-1',
          trackId: 'vt-root',
          start: Q.of(0),
          duration: Q.of(4),
          sourceKind: 'sequence',
          sourceId: 's-2',
        ),
      ];
      for (var i = 2; i <= 9; i++) {
        final nextId = i < 9 ? 's-${i + 1}' : 'asset-v1';
        (dDepth['sequences'] as List).add(
          _mkSequence(
            id: 's-$i',
            duration: Q.of(4),
            tracks: [
              _mkTrack(
                id: 'vt-$i',
                sequenceId: 's-$i',
                kind: 'video',
                items: [
                  _mkClip(
                    id: 'n-$i',
                    trackId: 'vt-$i',
                    start: Q.of(0),
                    duration: Q.of(4),
                    sourceKind: i < 9 ? 'sequence' : 'asset',
                    sourceId: nextId,
                    streamId: i < 9 ? null : 'asset-v1:stream-0',
                  ),
                ],
              ),
            ],
          ),
        );
      }
      expect(
        () => resolveNestedVideoLayersAt(dDepth, Q.of(1)),
        _throwsCode(nestDepth),
      );
    });

    test('parent-no-effects / child-has-effects yields leaf with hasEffects == true in resolveNestedExportAssetRefs', () {
      final d = _singleCompoundProject();
      (d['effects'] as List).add(
        _mkEffect(
          id: 'fx-leaf-op',
          ownerKind: 'clip',
          ownerId: 'leaf-v1',
          type: 'opacity',
          parameters: {'value': 0.5},
        ),
      );
      (((d['sequences'][1]['tracks'] as List).first as Map)['items'] as List)
          .first['effectIds'] = ['fx-leaf-op'];

      final refs = resolveNestedExportAssetRefs(d, onlyNestClipId: 'nest-1');
      expect(refs.length, 1);
      expect(refs.single.assetId, 'asset-v1');
      expect(refs.single.hasEffects, isTrue);
      expect(refs.single.opacityQ16, 32768);
    });

    test('root caption track works unchanged alongside nested clip', () {
      final d = _singleCompoundProject();
      (d['captions'] as List).add({
        'id': 'cap-1',
        'version': '1',
        'trackId': 'ct-root',
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(2).toJson(),
        },
        'text': 'Hello Nested',
        'style': {
          'fontFamily': 'Noto Sans',
          'fontSizePx': 36,
          'color': [1, 1, 1, 1],
          'outlineColor': [0, 0, 0, 1],
          'outlinePx': 2,
          'align': 'center',
        },
      });
      final entries = captionEntriesFromProjectJson(d);
      expect(entries.length, 1);
      expect(entries.single['text'], 'Hello Nested');
    });
  });

  group('T8: Honesty gates remain closed', () {
    test('SPEED_NEST_RUNTIME_CLOSED and nestRuntimeOpened / inChildPersistOpened unchanged', () {
      final speedView = SpeedMappingView(techniques: const []);
      final trackView = TrackEditAvailabilityView(techniques: const []);
      expect(speedNestRuntimeClosed, 'SPEED_NEST_RUNTIME_CLOSED');
      expect(speedView.nestRuntimeOpened, isFalse);
      expect(speedView.inChildPersistOpened, isFalse);
      expect(trackView.nestRuntimeOpened, isFalse);
    });
  });
}
