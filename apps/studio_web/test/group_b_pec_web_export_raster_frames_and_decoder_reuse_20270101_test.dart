@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_web/export_media_snapshot_web.dart';
import 'package:studio_web/wasm_program_compositor.dart';
import 'package:test/test.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _seqId = '01950000-0000-7000-8000-000000000102';
const _uriA = 'memory:media-a.mp4';

typedef _Json = Map<String, dynamic>;

ProjectDocument _fixture({
  int count = 1,
  int clipFrames = 60,
  int fpsN = 30,
  int fpsD = 1,
  int padFrames = 0,
  int srcStartFrames = 0,
}) {
  String clipId(int i) =>
      i < 26 ? 'clip-${String.fromCharCode(97 + i)}' : 'clip-n$i';
  Q t(int frames) => Q.of(frames * fpsD, fpsN);
  Map<String, dynamic> clip(int i) => {
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': clipId(i),
    'linkGroupId': null,
    'lockedFields': <String>[],
    'name': 'input.mp4',
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': _assetId,
      'kind': 'asset',
      'streamId': _streamId,
      'version': '1',
    },
    'sourceRange': {
      'duration': t(clipFrames).toJson(),
      'start': t(srcStartFrames + i * clipFrames).toJson(),
    },
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {
      'duration': t(clipFrames).toJson(),
      'start': t(i * clipFrames).toJson(),
    },
    'trackId': _v1Id,
    'version': '1',
  };
  return ProjectDocument.fromJson({
    'assets': [
      {
        'contentFingerprint': _hash,
        'externalLocator': null,
        'id': _assetId,
        'kind': 'video',
        'name': 'input.mp4',
        'originalBlobHash': _hash,
        'proxyRefs': <dynamic>[],
        'rightsId': _rightsId,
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
            'duration': Q.of(3600).toJson(),
            'height': 8,
            'id': _streamId,
            'nominalFrameRate': {'d': fpsD, 'n': fpsN},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 1000, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 8,
          },
        ],
        'version': '1',
      },
    ],
    'audioBuses': [
      {
        'effectIds': <String>[],
        'gainDb': 0,
        'id': 'bus-master',
        'inputBusIds': <String>[],
        'muted': false,
        'name': 'Master',
        'outputBusId': null,
        'pan': 0,
        'solo': false,
      },
    ],
    'blobs': [
      {
        'bytes': '1024',
        'hash': _hash,
        'mime': 'application/octet-stream',
        'packagePath': 'originals/${_hash.substring(7)}',
        'role': 'original',
      },
    ],
    'briefs': <dynamic>[],
    'captions': <dynamic>[],
    'characters': <dynamic>[],
    'defaultFontRef': null,
    'effects': <dynamic>[],
    'extensions': <String, dynamic>{},
    'fontRefs': <dynamic>[],
    'generationRecords': <dynamic>[],
    'imageDocuments': <dynamic>[],
    'linkGroups': <dynamic>[],
    'markers': <dynamic>[],
    'minReaderVersion': '2.0.0',
    'modelRefs': <dynamic>[],
    'namespace': {
      'appId': 'studio_web',
      'tenantId': 'local',
      'workspaceId': 'test',
    },
    'projectId': 'p-web-pec-3a',
    'requiredFeatures': <String>[],
    'retainedSources': <dynamic>[],
    'revision': '0',
    'rightsRecords': [
      {
        'allowedUses': <String>[],
        'assetIds': [_assetId],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'unknown',
        'id': _rightsId,
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'Test fixture.',
        'territories': <String>[],
        'verified': false,
      },
    ],
    'rootSequenceId': _seqId,
    'scenes': <dynamic>[],
    'schemaVersion': '2.0.0',
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'sequences': [
      {
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'height': 8,
          'pixelAspect': {'d': 1, 'n': '1'},
          'width': 8,
        },
        'duration': t(count * clipFrames + padFrames).toJson(),
        'frameRate': {'d': fpsD, 'n': fpsN},
        'id': _seqId,
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Main',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': null,
            'id': _v1Id,
            'items': [for (var i = 0; i < count; i++) clip(i)],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'V1',
            'order': 0,
            'sequenceId': _seqId,
            'solo': false,
            'syncLock': false,
            'targeted': false,
          },
        ],
        'version': '1',
        'workingColor': 'linear-rec709',
      },
    ],
    'shots': <dynamic>[],
    'title': 'Web PEC 3a Raster Frames & Decoder Reuse',
    'transitions': <dynamic>[],
  });
}

int _editCounter = 0;

ProjectDocument _edit(ProjectDocument d, List<EditOperation> ops) {
  for (final op in ops) {
    d = applyEdit(
      d,
      op,
      newId: () => 'pec3a-${++_editCounter}',
      nextVersion: (_) => '2',
    );
  }
  return d;
}

Q _f(int frames, {int fpsN = 30, int fpsD = 1}) => Q.of(frames * fpsD, fpsN);

SetRasterEffectKeyframe _rkf(
  String clip,
  String type,
  int frame,
  String param,
  double value, {
  String interpolation = 'linear',
  int fpsN = 30,
  int fpsD = 1,
}) => SetRasterEffectKeyframe(
  clip,
  type,
  _f(frame, fpsN: fpsN, fpsD: fpsD),
  param,
  value,
  interpolation: interpolation,
);

final _previews = <_Json>[];
final _exports = <_Json>[];
int _creates = 0;
int _closes = 0;

Map<String, dynamic> _frame() => {
  'width': 8,
  'height': 8,
  'rgba': List<int>.generate(8 * 8 * 4, (i) => i % 4 == 3 ? 255 : 32),
  'pts': '0',
  'startPts': '0',
  'timeBase': Q.of(1).toJson(),
  'packetsRead': 0,
};

void _installHost({
  bool includeCapabilities = true,
  bool linearRasterKeyframesV1 = true,
  bool continuousSubsegmentDecoderReuseV1 = true,
}) {
  final host = JSObject();
  void set(String name, JSFunction f) => host.setProperty(name.toJS, f);
  set('abiVersion', (() => 1).toJS);
  set(
    'create',
    ((JSString ns) {
      _creates++;
      return _creates;
    }).toJS,
  );
  set(
    'close',
    ((int h, JSString ns) {
      _closes++;
      return 0;
    }).toJS,
  );
  set('mountBytes', ((JSString path, JSUint8Array bytes) {}).toJS);
  set('unmountPath', ((JSString path) {}).toJS);
  if (includeCapabilities) {
    set(
      'capabilities',
      (() => {
        'ok': true,
        'value': {
          'abi': 1,
          'linearRasterKeyframesV1': linearRasterKeyframesV1,
          'continuousSubsegmentDecoderReuseV1':
              continuousSubsegmentDecoderReuseV1,
        },
      }.jsify()).toJS,
    );
  }
  set(
    'previewSync',
    ((int h, JSString ns, JSString recipe) {
      _previews.add(jsonDecode(recipe.toDart) as _Json);
      return jsonEncode({'ok': true, 'value': _frame()}).toJS;
    }).toJS,
  );
  set(
    'exportSync',
    ((int h, JSString ns, JSString recipe) {
      final decoded = jsonDecode(recipe.toDart) as _Json;
      _exports.add(decoded);
      return jsonEncode({
        'ok': true,
        'value': {
          'frames': decoded['frameCount'],
          'container': 'mp4',
          'preEncoderSamples': [_frame()],
        },
      }).toJS;
    }).toJS,
  );
  set(
    'readBytes',
    ((JSString path) => Uint8List.fromList([1, 2, 3, 4]).toJS).toJS,
  );
  globalContext.setProperty('studioMediaWasmHost'.toJS, host);
}

NormalizedTimelineSnapshot _snapshot(_Json json) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: json,
  burnCaptions: false,
);

Future<_Json> _exportRecipe(
  ProjectDocument d, {
  int? frames,
  int fpsN = 30,
  int fpsD = 1,
}) async {
  final compositor = tryCreateWasmProgramCompositor(
    canvasWidth: 8,
    canvasHeight: 8,
    liveDocument: () => d,
    resolveAssetUri: (_) => _uriA,
  );
  registerWasmEncodeS1Override(resolveAssetUri: (_) => _uriA);
  final duration = Q.fromJson(d.toJson()['sequences'][0]['duration']);
  final result = await encodeS1ProgramFrameSequence(
    compositor: compositor!,
    snapshot: _snapshot(d.toJson()),
    frameCount:
        frames ??
        FrameRate(fpsN, fpsD).frameIndex(duration, Rounding.tiesToEven).toInt(),
    outputPath: 'web-export:/out.mp4',
    fpsNum: fpsN,
    fpsDen: fpsD,
  );
  expect(result['stage'], 'wasm-sm_export');
  return _exports.last;
}

Future<_Json> _preview(
  ProjectDocument d,
  int frame, {
  int fpsN = 30,
  int fpsD = 1,
}) async {
  _previews.clear();
  await wasmPreviewDocumentAt(
    document: d,
    time: Q.of(frame * fpsD, fpsN),
    resolveAssetUri: (_) => _uriA,
    namespace: Namespace('studio_web', 'local', 'test'),
  );
  return _previews.last;
}

void main() {
  setUp(() {
    _previews.clear();
    _exports.clear();
    _creates = 0;
    _closes = 0;
    _editCounter = 0;
    webExportByteSnapshotStore.registerMediaBytes(
      _uriA,
      Uint8List.fromList([0, 0, 0, 1]),
    );
    _installHost();
  });

  test(
    'T1: lifts 32/64 dense limit with single-segment rasterEffectsFrames matching preview',
    () async {
      for (final totalFrames in [60, 120]) {
        _exports.clear();
        var d = _fixture(clipFrames: totalFrames);
        d = _edit(d, [
          _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
          _rkf('clip-a', 'colorBasic', totalFrames - 1, 'exposureStops', 1.5),
          _rkf('clip-a', 'crop', 0, 'left', 0.0),
          _rkf('clip-a', 'crop', totalFrames - 1, 'left', 0.25),
        ]);
        final recipe = await _exportRecipe(d);
        final segments = recipe['segments'] as List;
        expect(segments, hasLength(1));
        final seg = segments.first as Map;
        expect(seg.containsKey('rasterEffects'), isFalse);
        final frames = seg['rasterEffectsFrames'] as List;
        expect(frames, hasLength(totalFrames));
        final checkIndices = totalFrames == 60
            ? List<int>.generate(totalFrames, (i) => i)
            : <int>[0, 1, 29, 60, 90, 118, 119];
        for (final g in checkIndices) {
          final prev = await _preview(d, g);
          expect(frames[g], prev['rasterEffects'], reason: 'frame $g');
        }
        expect(_closes, _creates);
      }
    },
  );

  test(
    'T2: identity frames encode as null; constant raster omits rasterEffectsFrames',
    () async {
      // Partial-range animation: [0..10) identity, [10..50] linear ramp, (50..60) held
      var d = _fixture(clipFrames: 60);
      d = _edit(d, [
        _rkf('clip-a', 'colorBasic', 10, 'exposureStops', 0.0),
        _rkf('clip-a', 'colorBasic', 50, 'exposureStops', 2.0),
      ]);
      final recipe = await _exportRecipe(d);
      final seg = (recipe['segments'] as List).single as Map;
      expect(seg.containsKey('rasterEffects'), isFalse);
      final frames = seg['rasterEffectsFrames'] as List;
      expect(frames, hasLength(60));
      for (var g = 0; g <= 10; g++) {
        expect(frames[g], isNull, reason: 'identity frame $g');
      }
      expect(frames[30], isA<Map>());
      expect(frames[59], isA<Map>());

      // Constant keyframes (all equal) keep static rasterEffects and omit rasterEffectsFrames
      var constantDoc = _fixture(clipFrames: 60);
      constantDoc = _edit(constantDoc, [
        _rkf('clip-a', 'colorBasic', 0, 'exposureStops', 0.5),
        _rkf('clip-a', 'colorBasic', 59, 'exposureStops', 0.5),
      ]);
      final constRecipe = await _exportRecipe(constantDoc);
      final constSeg = (constRecipe['segments'] as List).single as Map;
      expect(constSeg.containsKey('rasterEffectsFrames'), isFalse);
      expect(constSeg['rasterEffects'], isA<Map>());
    },
  );

  test(
    'T3: orthogonal transformFrames + opacityFramesQ16 + rasterEffectsFrames and pad-to-ruler',
    () async {
      var d = _fixture(clipFrames: 40);
      d = _edit(d, [
        _rkf('clip-a', 'colorBasic', 0, 'exposureStops', 0.0),
        _rkf('clip-a', 'colorBasic', 39, 'exposureStops', 1.2),
        SetOpacityKeyframe('clip-a', _f(0), 0.25, interpolation: 'linear'),
        SetOpacityKeyframe('clip-a', _f(39), 1.0, interpolation: 'linear'),
        SetTransformKeyframe(
          'clip-a',
          _f(0),
          'translateX',
          0.0,
          interpolation: 'linear',
        ),
        SetTransformKeyframe(
          'clip-a',
          _f(39),
          'translateX',
          20.0,
          interpolation: 'linear',
        ),
      ]);
      final recipe = await _exportRecipe(d, frames: 60);
      final seg = (recipe['segments'] as List).single as Map;
      expect(seg['frameCount'], 60);
      final rf = seg['rasterEffectsFrames'] as List;
      final tf = seg['transformFrames'] as List;
      final op = seg['opacityFramesQ16'] as List;
      expect(rf, hasLength(60));
      expect(tf, hasLength(60));
      expect(op, hasLength(60));
      for (var g = 40; g < 60; g++) {
        expect(rf[g], rf[39], reason: 'padded raster frame $g');
        expect(tf[g], tf[39], reason: 'padded transform frame $g');
        expect(op[g], op[39], reason: 'padded opacity frame $g');
      }
      expect(_closes, _creates);
    },
  );

  test(
    'T4: multi-clip dense animation (3 x 40 = 120 varying frames) succeeds as 3 segments',
    () async {
      var d = _fixture(count: 3, clipFrames: 40);
      for (final id in ['clip-a', 'clip-b', 'clip-c']) {
        d = _edit(d, [
          _rkf(id, 'colorBasic', 0, 'exposureStops', -0.8),
          _rkf(id, 'colorBasic', 39, 'exposureStops', 0.8),
        ]);
      }
      final recipe = await _exportRecipe(d);
      final segments = recipe['segments'] as List;
      expect(segments, hasLength(3));
      for (var i = 0; i < 3; i++) {
        final seg = segments[i] as Map;
        expect(seg.containsKey('rasterEffects'), isFalse);
        expect(seg['rasterEffectsFrames'] as List, hasLength(40));
      }
      expect(_closes, _creates);
    },
  );

  test(
    'T5: legacy host without capabilities or with linearRasterKeyframesV1=false keeps 32/64 guard',
    () async {
      for (final includeCaps in [false, true]) {
        _exports.clear();
        _creates = 0;
        _closes = 0;
        _installHost(
          includeCapabilities: includeCaps,
          linearRasterKeyframesV1: false,
        );
        var d = _fixture(clipFrames: 35);
        d = _edit(d, [
          _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
          _rkf('clip-a', 'colorBasic', 34, 'exposureStops', 1.0),
        ]);
        Object? caught;
        try {
          await _exportRecipe(d);
        } catch (e) {
          caught = e;
        }
        expect(
          caught,
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED',
          ),
        );
        expect(_exports, isEmpty);
        expect(_closes, _creates);
      }
    },
  );

  test(
    'T6: preflight 4 MiB UTF-8 RECIPE_LIMIT guard rejects before exportProgram and closes media',
    () async {
      // 32000 frames of crop + colorBasic (~150 B/frame => ~4.8 MiB > 4 MiB).
      const total = 32000;
      var d = _fixture(clipFrames: total);
      d = _edit(d, [
        _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
        _rkf('clip-a', 'colorBasic', total - 1, 'exposureStops', 1.0),
        _rkf('clip-a', 'crop', 0, 'left', 0.0),
        _rkf('clip-a', 'crop', total - 1, 'left', 0.2),
      ]);
      Object? caught;
      try {
        await _exportRecipe(d);
      } catch (e) {
        caught = e;
      }
      expect(
        caught,
        isA<StudioException>().having((e) => e.code, 'code', 'RECIPE_LIMIT'),
      );
      expect(_exports, isEmpty);
      expect(_closes, _creates);
    },
  );

  test(
    'T7: varying raster keyframes inside transition window emit rasterEffectsFrames on capable host (3b); legacy host still refuses',
    () async {
      var d = _fixture(count: 2, clipFrames: 30);
      d = _edit(d, [
        SetDissolve('clip-a', 'clip-b', _f(5), _f(5)),
        _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
        _rkf('clip-a', 'colorBasic', 29, 'exposureStops', 1.0),
      ]);
      final recipe = await _exportRecipe(d);
      final segs = recipe['segments'] as List;
      final trans = [
        for (final s in segs)
          if ((s as Map)['secondary'] != null) s,
      ];
      expect(trans, isNotEmpty);
      final animated = [
        for (final seg in trans)
          if (seg.containsKey('rasterEffectsFrames')) seg,
      ];
      expect(animated, isNotEmpty);
      for (final seg in animated) {
        expect(seg.containsKey('rasterEffects'), isFalse);
        final frames = seg['rasterEffectsFrames'] as List;
        expect(frames, hasLength(seg['frameCount'] as int));
        final start = seg['startFrame'] as int;
        for (var i = 0; i < frames.length; i++) {
          final prev = await _preview(d, start + i);
          expect(frames[i], prev['rasterEffects'], reason: 'frame ${start + i}');
        }
      }
      expect(_closes, _creates);

      _installHost(linearRasterKeyframesV1: false);
      _exports.clear();
      Object? caught;
      try {
        await _exportRecipe(d);
      } catch (e) {
        caught = e;
      }
      expect(
        caught,
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED',
        ),
      );
      expect(_exports, isEmpty);
      expect(_closes, _creates);
    },
  );
}
