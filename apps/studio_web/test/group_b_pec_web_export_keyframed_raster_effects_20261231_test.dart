@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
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
final _ns = Namespace('studio_web', 'local', 'test');

typedef _Json = Map<String, dynamic>;

_Json _copy(Map value) => jsonDecode(jsonEncode(value)) as _Json;
dynamic _norm(dynamic value) => jsonDecode(jsonEncode(value));

/// Base document: [count] adjacent clips of [clipFrames] frames each at
/// [fpsN]/[fpsD]; sequence duration is count * clipFrames (plus [padFrames]).
ProjectDocument _fixture({
  int count = 1,
  int clipFrames = 10,
  int fpsN = 10,
  int fpsD = 1,
  int padFrames = 0,
  int srcStartFrames = 10,
  bool sharedSource = false,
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
      'start': t(sharedSource ? 0 : srcStartFrames + i * clipFrames).toJson(),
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
            'duration': Q.of(600).toJson(),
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
    'projectId': 'p-web-raster-kf',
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
    'title': 'Web Raster Keyframe Export',
    'transitions': <dynamic>[],
  });
}

int _editCounter = 0;

ProjectDocument _edit(ProjectDocument d, List<EditOperation> ops) {
  for (final op in ops) {
    d = applyEdit(
      d,
      op,
      newId: () => 'edit-${++_editCounter}',
      nextVersion: (_) => '2',
    );
  }
  return d;
}

ProjectDocument _mutate(ProjectDocument d, void Function(_Json) f) {
  final j = _copy(d.toJson());
  f(j);
  return ProjectDocument.fromJson(j);
}

List _items(_Json j) => j['sequences'][0]['tracks'][0]['items'] as List;

String _path(String uri) =>
    '/media/${sha256.convert(utf8.encode(uri)).toString().substring(0, 16)}.bin';

List<dynamic> _compiled(ProjectDocument d) => _norm(
  TimelineVideoGraph(
    d,
    allowSourceCanvasMismatch: true,
    ignoreCaptionsForSampling: true,
  ).compileDissolves({
    for (final c in _items(_copy(d.toJson())))
      if (c['enabled'] != false)
        c['id'] as String: {'path': _path(_uriA), 'streamIndex': 0},
  }),
) as List;

final _previews = <_Json>[];
final _exports = <_Json>[];

Map<String, dynamic> _frame() => {
  'width': 8,
  'height': 8,
  'rgba': List<int>.generate(8 * 8 * 4, (i) => i % 4 == 3 ? 255 : 32),
  'pts': '0',
  'startPts': '0',
  'timeBase': Q.of(1).toJson(),
  'packetsRead': 0,
};

void _installHost() {
  final host = JSObject();
  void set(String name, JSFunction f) => host.setProperty(name.toJS, f);
  set('abiVersion', (() => 1).toJS);
  set('create', ((JSString ns) => 1).toJS);
  set('close', ((int h, JSString ns) => 0).toJS);
  set('mountBytes', ((JSString path, JSUint8Array bytes) {}).toJS);
  set('unmountPath', ((JSString path) {}).toJS);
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

late ProjectDocument _liveDocument;

Future<_Json> _exportRecipe(
  ProjectDocument d, {
  int? frames,
  int fpsN = 10,
  int fpsD = 1,
}) async {
  _liveDocument = d;
  final live = _liveDocument;
  final compositor = tryCreateWasmProgramCompositor(
    canvasWidth: 8,
    canvasHeight: 8,
    liveDocument: () => live,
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

Future<List<dynamic>> _export(
  ProjectDocument d, {
  int? frames,
  int fpsN = 10,
  int fpsD = 1,
}) async =>
    (await _exportRecipe(d, frames: frames, fpsN: fpsN, fpsD: fpsD))['segments']
        as List;

Future<_Json> _preview(
  ProjectDocument d,
  int frame, {
  int fpsN = 10,
  int fpsD = 1,
}) async {
  _previews.clear();
  await wasmPreviewDocumentAt(
    document: d,
    time: Q.of(frame * fpsD, fpsN),
    resolveAssetUri: (_) => _uriA,
    namespace: _ns,
  );
  expect(_previews, hasLength(1));
  return _previews.single;
}

Future<Object> _expectRefused(
  ProjectDocument d,
  String code, {
  int? frames,
  int fpsN = 10,
  int fpsD = 1,
}) async {
  _exports.clear();
  Object? caught;
  try {
    await _export(d, frames: frames, fpsN: fpsN, fpsD: fpsD);
  } catch (e) {
    caught = e;
  }
  expect(caught, isNotNull, reason: 'expected refusal $code');
  expect(caught, isA<StudioException>().having((e) => e.code, 'code', code));
  expect(_exports, isEmpty, reason: 'exportProgram must not be called');
  return caught!;
}

/// Per-frame expansion of export segments.
class _FrameRecipe {
  _FrameRecipe(this.segment, this.offset);
  final Map segment;
  final int offset;
  Object? get raster => segment['rasterEffects'];
  Q get sourceTime {
    final start = Q.fromJson(segment['sourceStart']);
    return start;
  }
}

List<_FrameRecipe> _expand(List segments, int total) {
  final out = List<_FrameRecipe?>.filled(total, null);
  for (final raw in segments) {
    final s = raw as Map;
    final start = s['startFrame'] as int;
    final count = s['frameCount'] as int;
    for (var i = 0; i < count; i++) {
      final g = start + i;
      if (g < total) {
        expect(out[g], isNull, reason: 'overlap at frame $g');
        out[g] = _FrameRecipe(s, i);
      }
    }
  }
  for (var g = 0; g < total; g++) {
    expect(out[g], isNotNull, reason: 'gap at frame $g');
  }
  return out.cast<_FrameRecipe>();
}

Q _sourceAt(Map seg, int offset, int fpsN, int fpsD) =>
    Q.fromJson(seg['sourceStart']) +
    FrameRate(fpsN, fpsD).frameTime(BigInt.from(offset));

Object? _opacityAt(Map seg, int offset) {
  final arr = seg['opacityFramesQ16'];
  if (arr is List) return arr[offset];
  return seg['opacityQ16'] ?? 65536;
}

bool _isIdentityTransform(Object? v) =>
    v is Map &&
    identityTransform2d.keys.every((k) => v[k] == identityTransform2d[k]);

/// Preview omits an identity transform (true bypass); export schedules may
/// still carry explicit identity frames, which are equivalent.
Object? _normTransform(Object? v) => _isIdentityTransform(v) ? null : v;

Object? _transformAt(Map seg, int offset) {
  final arr = seg['transformFrames'];
  if (arr is List) return _normTransform(arr[offset]);
  return _normTransform(seg['transform2d']);
}

/// Compare every delivery frame of the export recipe with the preview recipe.
Future<void> _expectFrameParity(
  ProjectDocument d,
  List segments,
  int total, {
  int fpsN = 10,
  int fpsD = 1,
  bool checkSource = true,
}) async {
  final expanded = _expand(segments, total);
  for (var g = 0; g < total; g++) {
    final fr = expanded[g];
    final seg = fr.segment;
    final preview = await _preview(d, g, fpsN: fpsN, fpsD: fpsD);
    final isTransition = seg['secondary'] != null;
    if (isTransition) {
      expect(preview['secondary'], isNotNull, reason: 'frame $g');
      expect(
        (seg['secondary'] as Map)['rasterEffects'],
        preview['secondary']['rasterEffects'],
        reason: 'secondary raster frame $g',
      );
    }
    expect(
      seg['rasterEffects'],
      preview['rasterEffects'],
      reason: 'raster frame $g',
    );
    if (!isTransition) {
      for (final key in const ['opacityFramesQ16', 'transformFrames']) {
        final arr = seg[key];
        if (arr is List) {
          expect(arr, hasLength(seg['frameCount'] as int), reason: '$key len');
        }
      }
      if (checkSource) {
        expect(
          _sourceAt(seg, fr.offset, fpsN, fpsD),
          Q.fromJson(preview['time']),
          reason: 'source time frame $g',
        );
      }
      expect(
        _opacityAt(seg, fr.offset),
        preview['opacityQ16'] ?? 65536,
        reason: 'opacity frame $g',
      );
      expect(
        _transformAt(seg, fr.offset),
        _normTransform(preview['transform2d']),
        reason: 'transform frame $g',
      );
    }
  }
}

int _runsOf(List<Object?> values) {
  var runs = 0;
  String? prev;
  var first = true;
  for (final v in values) {
    final key = jsonEncode(v);
    if (first || key != prev) runs++;
    prev = key;
    first = false;
  }
  return runs;
}

Future<List<Object?>> _sampledRaster(
  ProjectDocument d,
  int total, {
  int fpsN = 10,
  int fpsD = 1,
}) async {
  final out = <Object?>[];
  for (var g = 0; g < total; g++) {
    out.add((await _preview(d, g, fpsN: fpsN, fpsD: fpsD))['rasterEffects']);
  }
  return out;
}

Q _f(int frames, {int fpsN = 10, int fpsD = 1}) => Q.of(frames * fpsD, fpsN);

SetRasterEffectKeyframe _kf(
  String clip,
  String type,
  int frame,
  String param,
  double value, {
  String interpolation = 'linear',
  int fpsN = 10,
  int fpsD = 1,
}) => SetRasterEffectKeyframe(
  clip,
  type,
  _f(frame, fpsN: fpsN, fpsD: fpsD),
  param,
  value,
  interpolation: interpolation,
);

void main() {
  setUp(() {
    _previews.clear();
    _exports.clear();
    _installHost();
    webExportByteSnapshotStore.registerMediaBytes(
      _uriA,
      Uint8List.fromList([10, 11, 12]),
    );
  });

  tearDown(() {
    encodeS1ProgramFrameSequenceOverride = null;
    globalContext.delete('studioMediaWasmHost'.toJS);
  });

  group('T1 passthrough', () {
    test(
      'no effects, static crop / colorBasic keep compiled segments',
      () async {
        final plain = _fixture(count: 2);
        expect(await _export(plain), equals(_compiled(plain)));

        final staticFx = _edit(plain, [
          SetClipCrop('clip-a', {...identityCrop, 'left': .1, 'right': .9}),
          SetClipColorBasic('clip-b', {
            ...identityColorBasic,
            'exposureStops': 1,
          }),
        ]);
        final segs = await _export(staticFx);
        expect(segs, equals(_compiled(staticFx)));
        expect(segs, hasLength(2));
        await _expectFrameParity(staticFx, segs, 20);
      },
    );

    test(
      'disabled animated effect and constant keyframes pass through',
      () async {
        final animated = _edit(_fixture(), [
          _kf('clip-a', 'crop', 0, 'left', .1, interpolation: 'hold'),
          _kf('clip-a', 'crop', 5, 'left', .3, interpolation: 'hold'),
        ]);
        final disabled = _mutate(animated, (j) {
          for (final e in j['effects'] as List) {
            if (e['type'] == 'crop') e['enabled'] = false;
          }
        });
        expect(await _export(disabled), equals(_compiled(disabled)));

        final constant = _edit(_fixture(), [
          _kf('clip-a', 'crop', 0, 'left', .2),
          _kf('clip-a', 'crop', 9, 'left', .2),
          _kf(
            'clip-a',
            'colorBasic',
            2,
            'contrast',
            1.5,
            interpolation: 'hold',
          ),
        ]);
        final segs = await _export(constant);
        expect(segs, equals(_compiled(constant)));
        expect(segs, hasLength(1));
        await _expectFrameParity(constant, segs, 10);
      },
    );
  });

  group('T2 hold and linear', () {
    for (final interpolation in ['hold', 'linear']) {
      test('crop alone ($interpolation) matches preview per frame', () async {
        final d = _edit(_fixture(), [
          _kf('clip-a', 'crop', 2, 'left', 0, interpolation: interpolation),
          _kf('clip-a', 'crop', 6, 'left', .4, interpolation: interpolation),
        ]);
        final segs = await _export(d);
        final sampled = await _sampledRaster(d, 10);
        expect(segs, hasLength(_runsOf(sampled)));
        expect(segs.length, greaterThan(1));
        await _expectFrameParity(d, segs, 10);
      });

      test('colorBasic alone ($interpolation) matches preview', () async {
        final d = _edit(_fixture(), [
          _kf(
            'clip-a',
            'colorBasic',
            1,
            'exposureStops',
            -1,
            interpolation: interpolation,
          ),
          _kf(
            'clip-a',
            'colorBasic',
            5,
            'exposureStops',
            2,
            interpolation: interpolation,
          ),
          _kf(
            'clip-a',
            'colorBasic',
            8,
            'saturation',
            .5,
            interpolation: interpolation,
          ),
        ]);
        final segs = await _export(d);
        final sampled = await _sampledRaster(d, 10);
        expect(segs, hasLength(_runsOf(sampled)));
        await _expectFrameParity(d, segs, 10);
      });

      test('crop + colorBasic combined ($interpolation)', () async {
        final d = _edit(_fixture(), [
          _kf('clip-a', 'crop', 0, 'top', 0, interpolation: interpolation),
          _kf('clip-a', 'crop', 4, 'top', .3, interpolation: interpolation),
          _kf(
            'clip-a',
            'colorBasic',
            3,
            'contrast',
            1,
            interpolation: interpolation,
          ),
          _kf(
            'clip-a',
            'colorBasic',
            7,
            'contrast',
            1.8,
            interpolation: interpolation,
          ),
        ]);
        final segs = await _export(d);
        final sampled = await _sampledRaster(d, 10);
        expect(segs, hasLength(_runsOf(sampled)));
        await _expectFrameParity(d, segs, 10);
      });
    }

    test('identity -> non-identity -> identity toggles key presence', () async {
      final d = _edit(_fixture(), [
        _kf('clip-a', 'crop', 0, 'left', 0, interpolation: 'hold'),
        _kf('clip-a', 'crop', 3, 'left', .25, interpolation: 'hold'),
        _kf('clip-a', 'crop', 7, 'left', 0, interpolation: 'hold'),
      ]);
      final segs = await _export(d);
      expect(segs, hasLength(3));
      expect((segs[0] as Map).containsKey('rasterEffects'), isFalse);
      expect(segs[1]['rasterEffects'], {
        'crop': {...identityCrop, 'left': .25},
      });
      expect((segs[2] as Map).containsKey('rasterEffects'), isFalse);
      expect(segs[0]['frameCount'], 3);
      expect(segs[1]['startFrame'], 3);
      expect(segs[1]['frameCount'], 4);
      expect(segs[2]['startFrame'], 7);
      await _expectFrameParity(d, segs, 10);
    });

    test('flat plateaus, before first and after last keyframe', () async {
      final d = _edit(_fixture(clipFrames: 12), [
        _kf('clip-a', 'colorBasic', 3, 'saturation', .2, interpolation: 'hold'),
        _kf('clip-a', 'colorBasic', 6, 'saturation', .2, interpolation: 'hold'),
        _kf('clip-a', 'colorBasic', 9, 'saturation', .8, interpolation: 'hold'),
      ]);
      final segs = await _export(d);
      // frames 0..8 hold .2 (before first keyframe holds first value), 9..11 .8
      expect(segs, hasLength(2));
      expect(segs[0]['frameCount'], 9);
      expect(segs[1]['startFrame'], 9);
      await _expectFrameParity(d, segs, 12);
    });
  });

  group('T3 time alignment', () {
    for (final rate in [
      [24, 1],
      [30000, 1001],
    ]) {
      test(
        '${rate[0]}/${rate[1]} fps with non-zero source start and preceding clip',
        () async {
          final fpsN = rate[0];
          final fpsD = rate[1];
          var d = _fixture(
            count: 2,
            clipFrames: 12,
            fpsN: fpsN,
            fpsD: fpsD,
            srcStartFrames: 5,
          );
          d = _edit(d, [
            _kf('clip-b', 'crop', 1, 'right', 1, fpsN: fpsN, fpsD: fpsD),
            _kf('clip-b', 'crop', 6, 'right', .6, fpsN: fpsN, fpsD: fpsD),
            _kf(
              'clip-b',
              'colorBasic',
              8,
              'exposureStops',
              1.5,
              interpolation: 'hold',
              fpsN: fpsN,
              fpsD: fpsD,
            ),
            SetOpacityKeyframe('clip-b', _f(0, fpsN: fpsN, fpsD: fpsD), .2),
            SetOpacityKeyframe('clip-b', _f(11, fpsN: fpsN, fpsD: fpsD), .9),
            SetTransformKeyframe(
              'clip-b',
              _f(0, fpsN: fpsN, fpsD: fpsD),
              'translateX',
              0,
            ),
            SetTransformKeyframe(
              'clip-b',
              _f(11, fpsN: fpsN, fpsD: fpsD),
              'translateX',
              2,
            ),
          ]);
          final recipe = await _exportRecipe(d, fpsN: fpsN, fpsD: fpsD);
          final segs = recipe['segments'] as List;
          expect(recipe['frameCount'], 24);
          expect(segs.length, greaterThan(2));
          expect(segs.length, lessThanOrEqualTo(2 + 32));
          // contiguous, no gaps / overlaps
          var end = 0;
          for (final s in segs) {
            expect(s['startFrame'], end);
            end += s['frameCount'] as int;
          }
          expect(end, 24);
          // first clip untouched
          expect(segs[0], equals(_compiled(d)[0]));
          await _expectFrameParity(d, segs, 24, fpsN: fpsN, fpsD: fpsD);
        },
      );
    }
  });

  group('T4 transitions', () {
    final b = Q.of(2, 10);
    Map<String, EditOperation> transitions() => {
      'dissolve': SetDissolve('clip-a', 'clip-b', b, b),
      'lumaWipe': SetLumaWipe('clip-a', 'clip-b', b, b, softness: .1),
      'push': SetPushTransition('clip-a', 'clip-b', b, b),
      'slide': SetSlideTransition('clip-a', 'clip-b', b, b),
      'wipe': SetWipeTransition('clip-a', 'clip-b', b, b),
      'dipToColor': SetDipToColorTransition('clip-a', 'clip-b', b, b),
      'irisWipe': SetIrisWipeTransition('clip-a', 'clip-b', b, b),
      'clockWipe': SetClockWipeTransition('clip-a', 'clip-b', b, b),
      'zoom': SetZoomTransition('clip-a', 'clip-b', b, b),
    };

    for (final key in transitions().keys) {
      test('$key: raster change inside window is refused', () async {
        final base = _edit(_fixture(count: 2), [transitions()[key]!]);
        // linear across the whole clip varies inside the window.
        final primary = _edit(base, [
          _kf('clip-a', 'crop', 0, 'left', 0),
          _kf('clip-a', 'crop', 9, 'left', .5),
        ]);
        await _expectRefused(
          primary,
          'WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED',
        );
        final secondary = _edit(base, [
          _kf('clip-b', 'colorBasic', 0, 'contrast', 1),
          _kf('clip-b', 'colorBasic', 9, 'contrast', 1.9),
        ]);
        await _expectRefused(
          secondary,
          'WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED',
        );
        final both = _edit(primary, [
          _kf('clip-b', 'colorBasic', 0, 'contrast', 1),
          _kf('clip-b', 'colorBasic', 9, 'contrast', 1.9),
        ]);
        await _expectRefused(
          both,
          'WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED',
        );
      });

      test(
        '$key: change outside window / constant hold inside succeeds',
        () async {
          final base = _edit(_fixture(count: 2), [transitions()[key]!]);
          final compiled = _compiled(base);
          final outside = _edit(base, [
            _kf('clip-a', 'crop', 0, 'left', .1, interpolation: 'hold'),
            _kf('clip-a', 'crop', 3, 'left', .3, interpolation: 'hold'),
            _kf(
              'clip-b',
              'colorBasic',
              6,
              'saturation',
              .4,
              interpolation: 'hold',
            ),
            _kf(
              'clip-b',
              'colorBasic',
              9,
              'saturation',
              .9,
              interpolation: 'hold',
            ),
          ]);
          final segs = await _export(outside);
          final trans = [
            for (final s in compiled)
              if ((s as Map)['secondary'] != null) s,
          ];
          expect(trans, isNotEmpty);
          final outTrans = [
            for (final s in segs)
              if ((s as Map)['secondary'] != null) s,
          ];
          expect(outTrans, hasLength(trans.length));
          for (var i = 0; i < trans.length; i++) {
            final progressKey = key == 'dissolve' ? 'mixFramesQ16' : key;
            expect((outTrans[i])[progressKey], (trans[i])[progressKey]);
            expect(outTrans[i]['startFrame'], trans[i]['startFrame']);
            expect(outTrans[i]['frameCount'], trans[i]['frameCount']);
          }
          await _expectFrameParity(outside, segs, 20);

          final constantHold = _edit(base, [
            _kf('clip-a', 'crop', 8, 'top', .2, interpolation: 'hold'),
            _kf('clip-a', 'crop', 9, 'top', .2, interpolation: 'hold'),
          ]);
          final held = await _export(constantHold);
          await _expectFrameParity(constantHold, held, 20);
        },
      );
    }
  });

  group('T5 padding and limits', () {
    test(
      'single segment padded to ruler is padded first, then split',
      () async {
        final d = _edit(_fixture(), [
          _kf('clip-a', 'crop', 0, 'left', 0, interpolation: 'hold'),
          _kf('clip-a', 'crop', 5, 'left', .3, interpolation: 'hold'),
          SetOpacityKeyframe('clip-a', Q.of(0), .25),
          SetOpacityKeyframe('clip-a', Q.of(1), .75),
        ]);
        final recipe = await _exportRecipe(d, frames: 13);
        final segs = recipe['segments'] as List;
        expect(recipe['frameCount'], 13);
        expect(segs, hasLength(2));
        expect(segs[0]['frameCount'], 5);
        expect(segs[1]['startFrame'], 5);
        expect(segs[1]['frameCount'], 8);
        final tail = segs[1]['opacityFramesQ16'] as List;
        expect(tail, hasLength(8));
        expect(tail.sublist(5), [tail[4], tail[4], tail[4]]);
        expect(segs[1]['rasterEffects'], {
          'crop': {...identityCrop, 'left': .3},
        });
        await _expectFrameParity(d, segs, 10);
        final expanded = _expand(segs, 13);
        for (var g = 10; g < 13; g++) {
          expect(expanded[g].raster, segs[1]['rasterEffects']);
        }
      },
    );

    ProjectDocument steps(
      int runs, {
      int clipFrames = 40,
      String clip = 'clip-a',
    }) {
      // hold steps: value changes at frames 1..runs-1 → exactly [runs] runs.
      return _edit(_fixture(clipFrames: clipFrames), [
        for (var i = 0; i < runs; i++)
          _kf(
            clip,
            'colorBasic',
            i,
            'exposureStops',
            (i.isEven ? 1 : -1) * (0.1 + i * 0.05),
            interpolation: 'hold',
          ),
      ]);
    }

    test('exactly 32 sub-segments succeed, 33 are refused', () async {
      final ok = steps(32);
      final segs = await _export(ok);
      expect(segs, hasLength(32));
      await _expectFrameParity(ok, segs, 40);

      await _expectRefused(
        steps(33),
        'WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED',
      );
    });

    test(
      'recipe-wide dynamic split sub-segments above 64 are refused',
      () async {
        ProjectDocument multi(int runsB) {
          final base = _fixture(count: 3, clipFrames: 40);
          return _edit(base, [
            for (final clip in ['clip-a', 'clip-b'])
              for (var i = 0; i < 32; i++)
                _kf(
                  clip,
                  'colorBasic',
                  i,
                  'exposureStops',
                  (i.isEven ? 1 : -1) * (0.1 + i * 0.05),
                  interpolation: 'hold',
                ),
            for (var i = 0; i < runsB; i++)
              _kf(
                'clip-c',
                'crop',
                i,
                'left',
                0.05 + i * 0.02,
                interpolation: 'hold',
              ),
          ]);
        }

        // 32 + 32 = 64 is allowed.
        final ok = await _export(multi(0 + 1));
        expect(ok, hasLength(65));
        await _expectRefused(
          multi(2),
          'WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED',
        );
      },
    );

    // TimelineVideoGraph scans every clip for each sampled frame, so a
    // 10,001-clip document is quadratic in Chrome. Exercise the same splitter
    // used by the export path with precompiled segments over a single clip.
    test('more than 10000 segments is refused with SEGMENT_LIMIT', () {
      const total = 10001;
      final d = _edit(
        _fixture(clipFrames: total, fpsN: 60, sharedSource: true),
        [
          _kf('clip-a', 'crop', 0, 'left', .2, fpsN: 60, interpolation: 'hold'),
          _kf('clip-a', 'crop', 1, 'left', .3, fpsN: 60, interpolation: 'hold'),
        ],
      );
      final graph = TimelineVideoGraph(
        d,
        allowSourceCanvasMismatch: true,
        ignoreCaptionsForSampling: true,
      );
      final json = _copy(d.toJson());
      final clips = [for (final c in _items(json)) Map<String, dynamic>.from(c)];
      final compiled = graph.compileDissolves({
        'clip-a': {'path': _path(_uriA), 'streamIndex': 0},
      });
      expect(compiled, hasLength(1));

      // 10,000 compiled segments: the first two-frame segment splits into two
      // at the hold change, producing 10,001 output segments.
      final segments = <Map<String, dynamic>>[
        {...compiled.single, 'startFrame': 0, 'frameCount': 2},
        for (var i = 2; i < total; i++)
          {
            ...compiled.single,
            'startFrame': i,
            'frameCount': 1,
            'sourceStart': Q.of(i, 60).toJson(),
          },
      ];
      expect(segments, hasLength(10000));
      expect(
        () => splitWebExportRasterKeyframeSegmentsForTesting(
          graph: graph,
          json: json,
          clips: clips,
          segments: segments,
          compiledFrameCounts: [
            for (final seg in segments) seg['frameCount'] as int,
          ],
          fpsNum: 60,
          fpsDen: 1,
        ),
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', 'SEGMENT_LIMIT')
              .having((e) => e.toString(), 'details', contains('10001')),
        ),
      );
      expect(_exports, isEmpty);
    });
  });

  test('T6 crossing crop curves propagate the original error', () async {
    // Each keyframe is valid on its own, but hold/linear curves cross between
    // keyframe times; inject directly so the sampler (not the edit) rejects.
    final base = _edit(_fixture(), [
      _kf('clip-a', 'crop', 0, 'left', .1, interpolation: 'hold'),
      _kf('clip-a', 'crop', 0, 'right', .9, interpolation: 'hold'),
    ]);
    final d = _mutate(base, (j) {
      final crop = (j['effects'] as List).singleWhere(
        (e) => e['type'] == 'crop',
      );
      final template = _copy((crop['keyframes'] as List).first as Map);
      Map kf(String param, int frame, double value, String interp) {
        final k = _copy(template);
        k['id'] = 'cross-$param-$frame';
        k['param'] = param;
        k['localTime'] = Q.of(frame, 10).toJson();
        k['value'] = value;
        k['interpolation'] = interp;
        return k;
      }

      crop['keyframes'] = [
        kf('left', 0, .1, 'hold'),
        kf('left', 2, .8, 'hold'),
        kf('right', 0, .9, 'linear'),
        kf('right', 6, .3, 'linear'),
      ];
    });
    Object? previewError;
    try {
      for (var g = 0; g < 10; g++) {
        await _preview(d, g);
      }
    } catch (e) {
      previewError = e;
    }
    expect(previewError, isA<StudioException>());
    final code = (previewError as StudioException).code;
    expect(code, 'CROP_RANGE');
    await _expectRefused(d, code);
  });
}
