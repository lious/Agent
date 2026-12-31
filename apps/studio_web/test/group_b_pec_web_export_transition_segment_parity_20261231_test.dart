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

ProjectDocument _fixtureDoc() {
  Map<String, dynamic> clip(String id, int startSec, int srcStartSec) => {
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': id,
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
      'duration': Q.of(1).toJson(),
      'start': Q.of(srcStartSec).toJson(),
    },
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {
      'duration': Q.of(1).toJson(),
      'start': Q.of(startSec).toJson(),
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
            'duration': Q.of(10).toJson(),
            'height': 8,
            'id': _streamId,
            'nominalFrameRate': {'d': 1, 'n': 10},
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
    'projectId': 'p-web-native-trans',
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
        'duration': Q.of(2).toJson(),
        'frameRate': {'d': 1, 'n': 10},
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
            'items': [clip('clip-a', 0, 1), clip('clip-b', 1, 2)],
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
    'title': 'Web Native Transition Guard',
    'transitions': <dynamic>[],
  });
}

const _uriA = 'memory:media-a.mp4';
const _uriB = 'memory:media-b.mp4';
final _ns = Namespace('studio_web', 'local', 'test');

typedef _Json = Map<String, dynamic>;

_Json _copy(Map value) => jsonDecode(jsonEncode(value)) as _Json;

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

List _items(_Json j) => j['sequences'][0]['tracks'][0]['items'] as List;

ProjectDocument _mutate(ProjectDocument d, void Function(_Json) f) {
  final j = _copy(d.toJson());
  f(j);
  return ProjectDocument.fromJson(j);
}

ProjectDocument _doc({int count = 2}) {
  final base = _fixtureDoc();
  if (count == 2) return base;
  return _mutate(base, (j) {
    final items = _items(j);
    final template = _copy(items.last as Map);
    if (items.length > count) items.removeRange(count, items.length);
    for (var i = items.length; i < count; i++) {
      final c = _copy(template);
      c['id'] = 'clip-${String.fromCharCode(97 + i)}';
      c['timelineRange']['start'] = Q.of(i).toJson();
      c['sourceRange']['start'] = Q.of(i + 1).toJson();
      items.add(c);
    }
    j['sequences'][0]['duration'] = Q.of(count).toJson();
  });
}

String _path(String uri) =>
    '/media/${sha256.convert(utf8.encode(uri)).toString().substring(0, 16)}.bin';

dynamic _norm(dynamic value) => jsonDecode(jsonEncode(value));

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
final _mounts = <String>[];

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
  set(
    'mountBytes',
    ((JSString path, JSUint8Array bytes) {
      _mounts.add(path.toDart);
    }).toJS,
  );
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

NormalizedTimelineSnapshot _snapshot(
  _Json json, {
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? masks,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? retime,
  List<Map<String, dynamic>> captions = const [],
  bool burnCaptions = true,
  Map<String, String>? mediaBin,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: captions,
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: json,
  clipColorGradesByClipId: grades,
  clipMotionMasksByClipId: masks,
  clipAdjustmentLayersByClipId: adjustments,
  clipRetimeByClipId: retime,
  burnCaptions: burnCaptions,
  mediaBinUriByAssetId: mediaBin,
);

late ProjectDocument _liveDocument;

Future<Map<String, dynamic>> _run(
  NormalizedTimelineSnapshot snapshot, {
  required int frames,
  PreviewAssetUriResolver? exportResolver,
}) {
  final live = _liveDocument;
  final compositor = tryCreateWasmProgramCompositor(
    canvasWidth: 8,
    canvasHeight: 8,
    liveDocument: () => live,
    resolveAssetUri: (_) => _uriA,
  );
  registerWasmEncodeS1Override(resolveAssetUri: exportResolver ?? (_) => _uriA);
  return encodeS1ProgramFrameSequence(
    compositor: compositor!,
    snapshot: snapshot,
    frameCount: frames,
    outputPath: 'web-export:/out.mp4',
    fpsNum: 10,
    fpsDen: 1,
  );
}

Future<List<dynamic>> _export(
  ProjectDocument d, {
  int? frames,
  NormalizedTimelineSnapshot? snapshot,
  PreviewAssetUriResolver? resolver,
}) async {
  _liveDocument = d;
  final duration = Q.fromJson(d.toJson()['sequences'][0]['duration']);
  final result = await _run(
    snapshot ?? _snapshot(d.toJson()),
    frames:
        frames ??
        FrameRate(10, 1).frameIndex(duration, Rounding.tiesToEven).toInt(),
    exportResolver: resolver,
  );
  expect(result['stage'], 'wasm-sm_export');
  expect(result['wasmMemfsOutputBytes'], greaterThan(0));
  return _exports.last['segments'] as List;
}

Future<_Json> _preview(ProjectDocument d, int frame) async {
  _previews.clear();
  await wasmPreviewDocumentAt(
    document: d,
    time: Q.of(frame, 10),
    resolveAssetUri: (_) => _uriA,
    namespace: _ns,
  );
  expect(_previews, hasLength(1));
  return _previews.single;
}

Matcher _refuses(String code, [String? path]) => throwsA(
  isA<StudioException>()
      .having((e) => e.code, 'code', code)
      .having((e) => path == null || e.path == path, 'path', isTrue),
);

Future<void> _expectRefused(
  ProjectDocument d,
  String code, {
  String? path,
  int? frames,
  NormalizedTimelineSnapshot? snapshot,
  PreviewAssetUriResolver? resolver,
}) async {
  _exports.clear();
  await expectLater(
    _export(d, frames: frames, snapshot: snapshot, resolver: resolver),
    _refuses(code, path),
  );
  expect(_exports, isEmpty);
}

Map<String, EditOperation> _transitions() {
  final b = Q.of(1, 5);
  return {
    'lumaWipe': SetLumaWipe('clip-a', 'clip-b', b, b, softness: .1),
    'push': SetPushTransition('clip-a', 'clip-b', b, b),
    'slide': SetSlideTransition('clip-a', 'clip-b', b, b),
    'wipe': SetWipeTransition('clip-a', 'clip-b', b, b),
    'dipToColor': SetDipToColorTransition('clip-a', 'clip-b', b, b),
    'irisWipe': SetIrisWipeTransition('clip-a', 'clip-b', b, b),
    'clockWipe': SetClockWipeTransition('clip-a', 'clip-b', b, b),
    'zoom': SetZoomTransition('clip-a', 'clip-b', b, b),
  };
}

ProjectDocument _dissolve() =>
    _edit(_doc(), [SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5))]);

ProjectDocument _animated(ProjectDocument d) => _edit(d, [
  SetOpacityKeyframe('clip-a', Q.of(0), .25),
  SetOpacityKeyframe('clip-a', Q.of(1), .75),
  SetTransformKeyframe('clip-a', Q.of(0), 'translateX', 1),
  SetTransformKeyframe('clip-a', Q.of(1), 'translateX', 3),
]);

void main() {
  setUp(() {
    _previews.clear();
    _exports.clear();
    _mounts.clear();
    _installHost();
    webExportByteSnapshotStore.registerMediaBytes(
      _uriA,
      Uint8List.fromList([10, 11, 12]),
    );
    webExportByteSnapshotStore.registerMediaBytes(
      _uriB,
      Uint8List.fromList([20, 21, 22]),
    );
  });

  tearDown(() {
    encodeS1ProgramFrameSequenceOverride = null;
    globalContext.delete('studioMediaWasmHost'.toJS);
  });

  test(
    'T1 cross-dissolve export and preview use the shared timeline recipe',
    () async {
      final d = _dissolve();
      final segments = await _export(d);
      expect(segments, equals(_compiled(d)));
      expect(segments, hasLength(4));
      for (final i in [0, 3]) {
        expect((segments[i] as Map).containsKey('secondary'), isFalse);
        expect((segments[i] as Map).containsKey('mixFramesQ16'), isFalse);
      }
      final graph = TimelineVideoGraph(d, allowSourceCanvasMismatch: true);
      final mixes = <dynamic>[];
      for (final i in [1, 2]) {
        final transition = segments[i] as Map;
        final start = i == 1 ? 8 : 10;
        expect(transition['startFrame'], start);
        expect(transition['frameCount'], 2);
        expect(transition['secondary']['path'], _path(_uriA));
        expect(transition['sourceStart'], Q.of(start + 10, 10).toJson());
        expect(
          transition['secondary']['sourceStart'],
          Q.of(start + 10, 10).toJson(),
        );
        mixes.addAll(transition['mixFramesQ16'] as List);
      }
      expect(mixes, [
        for (var f = 8; f < 12; f++) graph.sample(Q.of(f, 10)).mixQ16,
      ]);
      expect(mixes.toSet().length, greaterThan(1));
      final transition = segments[1] as Map;

      final preview = await _preview(d, 10);
      expect(preview['mixQ16'], graph.sample(Q.of(1)).mixQ16);
      expect(preview['mixQ16'], greaterThan(0));
      expect(preview['secondary']['path'], transition['secondary']['path']);
      for (final key in _transitions().keys) {
        expect(preview.containsKey(key), isFalse);
      }
      final plainPreview = await _preview(d, 0);
      expect(plainPreview.containsKey('secondary'), isFalse);
      expect(plainPreview.containsKey('mixQ16'), isFalse);
    },
  );

  for (final key in _transitions().keys) {
    test(
      'T2 $key aligns Web preview and Web export, including right raster effects',
      () async {
        final raster = {
          'crop': {...identityCrop, 'left': .1, 'right': .9},
          'colorBasic': {...identityColorBasic, 'exposureStops': 1.0},
        };
        final d = _edit(_doc(), [
          SetClipCrop('clip-b', raster['crop']!),
          SetClipColorBasic('clip-b', raster['colorBasic']!),
          _transitions()[key]!,
        ]);
        final segments = await _export(d);
        expect(segments, equals(_compiled(d)));
        final transitions = segments
            .where((s) => s['secondary'] != null)
            .toList();
        expect(transitions, isNotEmpty);

        final graph = TimelineVideoGraph(d, allowSourceCanvasMismatch: true);
        for (final raw in transitions) {
          final segment = raw as Map;
          expect(segment.containsKey('mixFramesQ16'), isFalse);
          final progress = segment[key]['progress'] as List;
          expect(progress, hasLength(segment['frameCount'] as int));
          expect(segment['secondary']['rasterEffects'], raster);
          for (var i = 0; i < progress.length; i++) {
            final frame = (segment['startFrame'] as int) + i;
            final point = graph.sample(Q.of(frame, 10));
            final Map<String, Object?>? expected = switch (key) {
              'lumaWipe' => point.lumaWipe?.toRecipe(),
              'push' => point.push?.toRecipe(),
              'slide' => point.slide?.toRecipe(),
              'wipe' => point.wipe?.toRecipe(),
              'dipToColor' => point.dipToColor?.toRecipe(),
              'irisWipe' => point.irisWipe?.toRecipe(),
              'clockWipe' => point.clockWipe?.toRecipe(),
              'zoom' => point.zoom?.toRecipe(),
              _ => null,
            };
            expect(expected, isNotNull);
            final preview = await _preview(d, frame);
            expect(preview[key], equals(_norm(expected)));
            expect(preview[key]['p'], equals(progress[i]));
            expect(preview.containsKey('mixQ16'), isFalse);
            expect(preview['secondary']['path'], segment['secondary']['path']);
            expect(
              preview['secondary']['rasterEffects'],
              equals(segment['secondary']['rasterEffects']),
            );
            for (final other in _transitions().keys.where((k) => k != key)) {
              expect(preview.containsKey(other), isFalse);
              expect(segment.containsKey(other), isFalse);
            }
          }
        }
        for (final s in segments.where((s) => s['secondary'] == null)) {
          expect((s as Map).containsKey(key), isFalse);
        }
      },
    );
  }

  test(
    'T3 static document opacity, transform and raster effects are exported',
    () async {
      final transform = {
        ...identityTransform2d,
        'scaleX': .5,
        'translateX': 1.0,
      };
      final crop = {...identityCrop, 'left': .1, 'top': .2};
      final color = {...identityColorBasic, 'exposureStops': 1.0};
      final d = _edit(_doc(), [
        SetClipOpacity('clip-a', .5),
        SetClipTransform('clip-a', transform),
        SetClipCrop('clip-a', crop),
        SetClipColorBasic('clip-b', color),
      ]);
      final segments = await _export(d);
      expect(segments, equals(_compiled(d)));
      expect(segments[0]['opacityQ16'], 32768);
      expect(segments[0]['transform2d'], transform);
      expect(segments[0]['rasterEffects'], {'crop': crop});
      expect(segments[1]['opacityQ16'], 65536);
      expect(segments[1]['rasterEffects'], {'colorBasic': color});
      expect((segments[1] as Map).containsKey('transform2d'), isFalse);
    },
  );

  test(
    'T3 keyframed document opacity and transform are exported per frame',
    () async {
      final d = _animated(_doc(count: 1));
      final segments = await _export(d);
      expect(segments, equals(_compiled(d)));
      final s = segments.single as Map;
      expect(s.containsKey('opacityQ16'), isFalse);
      expect(s['opacityFramesQ16'], [
        for (var f = 0; f < 10; f++) ((.25 + .5 * f / 10) * 65536).round(),
      ]);
      final transforms = s['transformFrames'] as List;
      expect(transforms, hasLength(10));
      final graph = TimelineVideoGraph(d, allowSourceCanvasMismatch: true);
      for (var f = 0; f < 10; f++) {
        final preview = await _preview(d, f);
        expect(preview['opacityQ16'], (s['opacityFramesQ16'] as List)[f]);
        expect(
          preview['transform2d'],
          _norm(graph.sample(Q.of(f, 10)).transform2d),
        );
      }
      expect(transforms.first, isNot(equals(transforms.last)));
    },
  );

  test('T4 disabled clip is omitted and does not require its media', () async {
    const otherAsset = '01a21091-0dd7-7ab3-881f-1f870ad6f1c4';
    final d = _mutate(_doc(), (j) {
      final asset = _copy(j['assets'][0] as Map);
      asset['id'] = otherAsset;
      asset['streams'][0]['id'] = '$otherAsset:stream-0';
      (j['assets'] as List).add(asset);
      (j['rightsRecords'][0]['assetIds'] as List).add(otherAsset);
      final disabled = _items(j)[1] as Map;
      disabled['enabled'] = false;
      disabled['source']['id'] = otherAsset;
      disabled['source']['streamId'] = '$otherAsset:stream-0';
    });
    final resolved = <String>[];
    final segments = await _export(
      d,
      frames: 10,
      resolver: (id) {
        resolved.add(id);
        return id == _assetId ? _uriA : null;
      },
    );
    expect(resolved, [_assetId]);
    expect(segments, equals(_compiled(_doc(count: 1))));
  });

  test(
    'T4 middle and leading disabled clips leave refused timeline gaps',
    () async {
      final middle = _mutate(_doc(count: 3), (j) {
        _items(j)[1]['enabled'] = false;
      });
      expect(_compiled(middle), hasLength(2));
      await _expectRefused(middle, 'WEB_WASM_EXPORT_TIMELINE_GAP');

      final leading = _mutate(_doc(), (j) {
        _items(j)[0]['enabled'] = false;
      });
      await _expectRefused(leading, 'WEB_WASM_EXPORT_TIMELINE_GAP');
    },
  );

  test('T4 disabled trailing clip follows existing duration rules', () async {
    final d = _mutate(_doc(count: 3), (j) {
      _items(j)[2]['enabled'] = false;
    });
    await _expectRefused(d, 'WEB_WASM_EXPORT_DURATION_SHORT');
    final shorter = await _export(d, frames: 20);
    expect(shorter, equals(_compiled(d)));
    expect(shorter, hasLength(2));

    _mounts.clear();
    final allDisabled = _mutate(_doc(), (j) {
      for (final c in _items(j)) {
        c['enabled'] = false;
      }
    });
    await _expectRefused(
      allDisabled,
      'S1_EMPTY_TRACK',
      resolver: (_) => throw StateError('disabled clip media resolved'),
    );
    expect(_mounts, isEmpty);
  });

  test('T4 disabled clip with enabled Push transition is refused', () async {
    final pushed = _edit(_doc(), [_transitions()['push']!]);
    final d = _mutate(pushed, (j) {
      _items(j)[1]['enabled'] = false;
    });
    await _expectRefused(d, 'GRAPH_SOURCE_REQUIRED');
  });

  test(
    'T5 plain single and multiple clips preserve legacy segment fields',
    () async {
      for (final count in [1, 2, 3]) {
        final segments = await _export(_doc(count: count));
        expect(segments, [
          for (var i = 0; i < count; i++)
            {
              'path': _path(_uriA),
              'startFrame': i * 10,
              'frameCount': 10,
              'sourceStart': Q.of(i + 1).toJson(),
              'streamIndex': 0,
              'opacityQ16': 65536,
            },
        ]);
      }
    },
  );

  test(
    'T5 short single clip is padded together with its keyframe arrays',
    () async {
      final plain = await _export(_doc(count: 1), frames: 13);
      expect(plain.single['frameCount'], 13);
      expect((plain.single as Map).containsKey('opacityFramesQ16'), isFalse);
      expect((plain.single as Map).containsKey('transformFrames'), isFalse);

      final d = _animated(_doc(count: 1));
      final original = _compiled(d).single as Map;
      final padded = (await _export(d, frames: 13)).single as Map;
      expect(padded['startFrame'], 0);
      expect(padded['frameCount'], 13);
      for (final key in ['opacityFramesQ16', 'transformFrames']) {
        final before = original[key] as List;
        expect(before, hasLength(10));
        expect(padded[key], [...before, before.last, before.last, before.last]);
      }

      await _expectRefused(
        _doc(),
        'WEB_WASM_EXPORT_DURATION_SHORT',
        frames: 23,
      );
    },
  );

  test('T5 export preserves all three media URI resolution paths', () async {
    final d = _doc(count: 1);
    final direct = await _export(
      d,
      snapshot: _snapshot(d.toJson(), mediaBin: {_assetId: _uriB}),
    );
    expect(direct.single['path'], _path(_uriA));

    for (final bin in [
      {_assetId: _uriB, 'asset-$_assetId': _uriA},
      {'asset-$_assetId': _uriB},
    ]) {
      _mounts.clear();
      final segments = await _export(
        d,
        resolver: (_) => null,
        snapshot: _snapshot(d.toJson(), mediaBin: bin),
      );
      expect(segments.single['path'], _path(_uriB));
      expect(_mounts, contains(_path(_uriB)));
    }
    await _expectRefused(
      d,
      'WEB_WASM_MEDIA_URI_MISSING',
      resolver: (_) => null,
    );
    await _expectRefused(
      d,
      'WEB_WASM_MEDIA_BYTES_MISSING',
      resolver: (_) => 'memory:missing.mp4',
    );
  });

  test('T6 enabled speed curve averaging 1x is refused; removed curve allows export', () async {
    final d = _edit(_doc(), [
      SetSpeedCurve('clip-a', [
        SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(1, 2), Q.of(3, 2)),
        SpeedCurvePoint(Q.of(1), Q.of(1, 2)),
      ]),
    ]);
    final clip = _items(_copy(d.toJson()))[0] as Map;
    expect(clip['timeMap'], {'kind': 'linear', 'rate': Q.of(1).toJson()});
    expect(speedCurveMapForClip(_copy(d.toJson()), clip), isNotNull);
    await _expectRefused(d, 'WEB_WASM_EXPORT_RETIME_NOT_MAPPED');

    final effectId = (d.toJson()['effects'] as List).single['id'] as String;
    final removedCurve = _edit(d, [RemoveSpeedCurve(effectId)]);
    expect(await _export(removedCurve), equals(_compiled(_doc())));
  });

  test(
    'T6 muted single video track is refused, including a muted solo track',
    () async {
      for (final solo in [false, true]) {
        final d = _mutate(_doc(), (j) {
          j['sequences'][0]['tracks'][0]['muted'] = true;
          j['sequences'][0]['tracks'][0]['solo'] = solo;
        });
        await _expectRefused(
          d,
          'UNSUPPORTED_EDIT_TECHNIQUE',
          path: 'WEB_WASM_EXPORT_HIDDEN_VIDEO_TRACK_UNSUPPORTED',
        );
      }
      final solo = _mutate(_doc(), (j) {
        j['sequences'][0]['tracks'][0]['solo'] = true;
      });
      expect(await _export(solo), equals(_compiled(solo)));
    },
  );

  test(
    'T6 existing professional and caption guards retain codes and priority',
    () async {
      final d = _mutate(_doc(), (j) {
        j['sequences'][0]['tracks'][0]['muted'] = true;
      });
      final cases = <(String, NormalizedTimelineSnapshot)>[
        (
          'CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED',
          _snapshot(
            d.toJson(),
            grades: {
              'clip-a': {'lift': .1},
            },
            masks: {
              'clip-a': {'mask': 'circle'},
            },
          ),
        ),
        (
          'CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED',
          _snapshot(
            d.toJson(),
            masks: {
              'clip-a': {'mask': 'circle'},
            },
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 1.0},
            },
          ),
        ),
        (
          'CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED',
          _snapshot(
            d.toJson(),
            adjustments: {
              'clip-a': {'adjustment': true, 'lift': 1.0},
            },
            retime: {
              'clip-a': {'pecReverse': true},
            },
          ),
        ),
        (
          'CLIP_RETIME_WEB_EXPORT_UNSUPPORTED',
          _snapshot(
            d.toJson(),
            retime: {
              'clip-a': {'pecReverse': true},
            },
          ),
        ),
        (
          'CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
          _snapshot(
            d.toJson(),
            captions: [
              {
                'id': 'cap-1',
                'text': 'Hello',
                'timelineRange': {
                  'start': Q.of(0).toJson(),
                  'duration': Q.of(1).toJson(),
                },
              },
            ],
          ),
        ),
      ];
      for (final c in cases) {
        await _expectRefused(d, c.$1, snapshot: c.$2);
      }
    },
  );

  test('T6 multi-track, nested and non-1x time maps remain refused', () async {
    final base = _doc();
    final multi = _copy(base.toJson());
    final second = _copy(multi['sequences'][0]['tracks'][0] as Map);
    second['id'] = 'track-v2';
    second['order'] = 1;
    second['items'] = <dynamic>[];
    (multi['sequences'][0]['tracks'] as List).add(second);
    await _expectRefused(
      base,
      'S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED',
      snapshot: _snapshot(ProjectDocument.fromJson(multi).toJson()),
    );

    final nested = _copy(base.toJson());
    final nestedSeq = _copy(nested['sequences'][0] as Map);
    nestedSeq['id'] = 'nested-sequence';
    nestedSeq['tracks'][0]['id'] = 'nested-track';
    nestedSeq['tracks'][0]['sequenceId'] = 'nested-sequence';
    for (final c in nestedSeq['tracks'][0]['items'] as List) {
      c['id'] = 'nested-${c['id']}';
      c['trackId'] = 'nested-track';
    }
    (nested['sequences'] as List).add(nestedSeq);
    _items(nested)[0]['source'] = {
      'kind': 'sequence',
      'id': 'nested-sequence',
      'streamId': null,
      'version': '1',
    };
    await _expectRefused(
      base,
      'UNSUPPORTED_EDIT_TECHNIQUE',
      path: 'WEB_WASM_EXPORT_NEST_UNSUPPORTED',
      snapshot: _snapshot(nested),
    );

    final fast = _mutate(base, (j) {
      _items(j)[0]['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      _items(j)[0]['sourceRange']['duration'] = Q.of(2).toJson();
    });
    await _expectRefused(fast, 'WEB_WASM_EXPORT_RETIME_NOT_MAPPED');
  });

  test('T6 unsupported dissolve profile remains fail-closed', () async {
    final d = _mutate(_dissolve(), (j) {
      _items(j)[0]['enabled'] = false;
    });
    await _expectRefused(d, 'TRANSITION_PROFILE_UNSUPPORTED');
  });
}
