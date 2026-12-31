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


const List<String> _progressKeys = [
  'mixFramesQ16',
  'lumaWipe',
  'push',
  'slide',
  'wipe',
  'dipToColor',
  'irisWipe',
  'clockWipe',
  'zoom',
];

final Q _b = _f(5);

Map<String, EditOperation> _transitions() => {
  'dissolve': SetDissolve('clip-a', 'clip-b', _b, _b),
  'lumaWipe': SetLumaWipe('clip-a', 'clip-b', _b, _b, softness: .1),
  'push': SetPushTransition('clip-a', 'clip-b', _b, _b),
  'slide': SetSlideTransition('clip-a', 'clip-b', _b, _b),
  'wipe': SetWipeTransition('clip-a', 'clip-b', _b, _b),
  'dipToColor': SetDipToColorTransition('clip-a', 'clip-b', _b, _b),
  'irisWipe': SetIrisWipeTransition('clip-a', 'clip-b', _b, _b),
  'clockWipe': SetClockWipeTransition('clip-a', 'clip-b', _b, _b),
  'zoom': SetZoomTransition('clip-a', 'clip-b', _b, _b),
};

ProjectDocument _base({String kind = 'dissolve', int clipFrames = 30}) => _edit(
  _fixture(count: 2, clipFrames: clipFrames),
  [_transitions()[kind]!],
);

List<EditOperation> _primaryLinear(int clipFrames) => [
  _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
  _rkf('clip-a', 'colorBasic', clipFrames - 1, 'exposureStops', 1.0),
];

List<EditOperation> _secondaryLinear(int clipFrames) => [
  _rkf('clip-b', 'crop', 0, 'left', 0.0),
  _rkf('clip-b', 'crop', clipFrames - 1, 'left', 0.4),
];

List<Map<String, dynamic>> _compiled(ProjectDocument d) {
  final items =
      ((d.toJson()['sequences'] as List).first as Map)['tracks'][0]['items']
          as List;
  return TimelineVideoGraph(
    d,
    allowSourceCanvasMismatch: true,
    ignoreCaptionsForSampling: true,
  ).compileDissolves({
    for (final c in items)
      if ((c as Map)['enabled'] != false)
        c['id'] as String: {'path': '/media/x.bin', 'streamIndex': 0},
  });
}

List<Map> _transitionSegments(List segs) => [
  for (final s in segs)
    if ((s as Map)['secondary'] != null) s,
];

Object? _rasterAt(Map side, int offset) {
  final frames = side['rasterEffectsFrames'];
  if (frames is List) return frames[offset];
  return side['rasterEffects'];
}

/// Every delivery frame of every transition segment: primary and secondary
/// raster values (per-frame array or static) equal the preview recipe.
Future<void> _expectTransitionParity(
  ProjectDocument d,
  List segs,
  int total,
) async {
  final byFrame = <int, MapEntry<Map, int>>{};
  for (final raw in segs) {
    final s = raw as Map;
    for (var i = 0; i < (s['frameCount'] as int); i++) {
      byFrame[(s['startFrame'] as int) + i] = MapEntry(s, i);
    }
  }
  var transitionFrames = 0;
  for (var g = 0; g < total; g++) {
    final entry = byFrame[g];
    expect(entry, isNotNull, reason: 'gap at frame $g');
    final seg = entry!.key;
    if (seg['secondary'] == null) continue;
    transitionFrames++;
    final preview = await _preview(d, g);
    expect(preview['secondary'], isNotNull, reason: 'preview frame $g');
    expect(
      _rasterAt(seg, entry.value),
      preview['rasterEffects'],
      reason: 'primary raster frame $g',
    );
    expect(
      _rasterAt(seg['secondary'] as Map, entry.value),
      (preview['secondary'] as Map)['rasterEffects'],
      reason: 'secondary raster frame $g',
    );
  }
  expect(transitionFrames, greaterThan(0));
}

void _expectProgressUnchanged(ProjectDocument d, List segs, String kind) {
  final compiled = _transitionSegments(_compiled(d));
  final out = _transitionSegments(segs);
  expect(out, hasLength(compiled.length));
  final key = kind == 'dissolve' ? 'mixFramesQ16' : kind;
  for (var i = 0; i < compiled.length; i++) {
    expect(out[i]['startFrame'], compiled[i]['startFrame']);
    expect(out[i]['frameCount'], compiled[i]['frameCount']);
    for (final k in _progressKeys) {
      expect(out[i][k], compiled[i][k], reason: '$kind progress $k');
    }
    expect(out[i].containsKey(key), isTrue, reason: '$kind has $key');
    for (final k in const ['opacityFramesQ16', 'transformFrames']) {
      expect(out[i][k], compiled[i][k], reason: 'primary $k');
      expect(
        (out[i]['secondary'] as Map)[k],
        (compiled[i]['secondary'] as Map)[k],
        reason: 'secondary $k',
      );
    }
  }
}

Future<Object?> _caught(ProjectDocument d) async {
  _exports.clear();
  try {
    await _exportRecipe(d);
    return null;
  } catch (e) {
    return e;
  }
}

Matcher _code(String code) =>
    isA<StudioException>().having((e) => e.code, 'code', code);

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

  test('T1: dissolve window with linear primary raster emits primary rasterEffectsFrames', () async {
    final d = _edit(_base(), _primaryLinear(30));
    final recipe = await _exportRecipe(d);
    final segs = recipe['segments'] as List;
    // compileDissolves may cut the transition window at the edit point, so
    // the window can span more than one transition segment.
    final trans = _transitionSegments(segs);
    expect(trans, isNotEmpty);
    final animated = [
      for (final seg in trans)
        if (seg.containsKey('rasterEffectsFrames')) seg,
    ];
    expect(animated, isNotEmpty);
    for (final seg in animated) {
      expect(seg.containsKey('rasterEffects'), isFalse);
      expect(
        seg['rasterEffectsFrames'] as List,
        hasLength(seg['frameCount'] as int),
      );
    }
    expect(
      animated.any((seg) => (seg['rasterEffectsFrames'] as List).length > 1),
      isTrue,
    );
    for (final seg in trans) {
      expect((seg['secondary'] as Map).containsKey('rasterEffectsFrames'), isFalse);
    }
    _expectProgressUnchanged(d, segs, 'dissolve');
    await _expectTransitionParity(d, segs, 60);
    expect(_closes, _creates);
  });

  test('T2: dissolve window with linear secondary crop emits secondary rasterEffectsFrames in clip-b local time', () async {
    final d = _edit(_base(), _secondaryLinear(30));
    final recipe = await _exportRecipe(d);
    final segs = recipe['segments'] as List;
    final trans = _transitionSegments(segs);
    expect(trans, isNotEmpty);
    final animated = [
      for (final seg in trans)
        if ((seg['secondary'] as Map).containsKey('rasterEffectsFrames')) seg,
    ];
    expect(animated, isNotEmpty);
    for (final seg in animated) {
      final secondary = seg['secondary'] as Map;
      expect(secondary.containsKey('rasterEffects'), isFalse);
      final frames = secondary['rasterEffectsFrames'] as List;
      expect(frames, hasLength(seg['frameCount'] as int));
      // Each emitted frame equals the preview's incoming-side raster, which
      // is sampled at clip-b local time.
      final start = seg['startFrame'] as int;
      for (var i = 0; i < frames.length; i++) {
        final preview = await _preview(d, start + i);
        expect(
          frames[i],
          (preview['secondary'] as Map)['rasterEffects'],
          reason: 'secondary frame ${start + i}',
        );
      }
    }
    for (final seg in trans) {
      expect(seg.containsKey('rasterEffectsFrames'), isFalse);
    }
    _expectProgressUnchanged(d, segs, 'dissolve');
    await _expectTransitionParity(d, segs, 60);
    expect(_closes, _creates);
  });

  test('T3: both sides vary (primary linear, secondary hold stepping inside window) and stay independent', () async {
    // clip-b local time in the window runs from -5 frames, so the hold step is
    // placed at clip-b local frame 2 (inside the incoming half of the window).
    final d = _edit(_base(), [
      ..._primaryLinear(30),
      _rkf('clip-b', 'colorBasic', 0, 'contrast', 1.0, interpolation: 'hold'),
      _rkf('clip-b', 'colorBasic', 2, 'contrast', 1.8, interpolation: 'hold'),
    ]);
    final recipe = await _exportRecipe(d);
    final segs = recipe['segments'] as List;
    final trans = _transitionSegments(segs);
    expect(trans, isNotEmpty);
    var sawPrimary = false;
    var sawSecondary = false;
    for (final seg in trans) {
      final secondarySide = seg['secondary'] as Map;
      final primary = seg['rasterEffectsFrames'];
      final secondary = secondarySide['rasterEffectsFrames'];
      if (primary is List) {
        sawPrimary = true;
        expect(seg.containsKey('rasterEffects'), isFalse);
        expect(primary, hasLength(seg['frameCount'] as int));
      }
      if (secondary is List) {
        sawSecondary = true;
        expect(secondarySide.containsKey('rasterEffects'), isFalse);
        expect(secondary, hasLength(seg['frameCount'] as int));
      }
    }
    expect(sawPrimary, isTrue);
    expect(sawSecondary, isTrue);
    // The primary ramp varies in the outgoing half and the secondary hold
    // steps in the incoming half, so the two sides need not vary inside the
    // same compiled transition segment; independence is checked per frame.
    final secondaryFrames = [
      for (final seg in trans)
        if ((seg['secondary'] as Map)['rasterEffectsFrames'] is List)
          ...(seg['secondary'] as Map)['rasterEffectsFrames'] as List,
    ];
    expect(secondaryFrames.any((v) => v == null), isTrue);
    expect(
      secondaryFrames.any(
        (v) =>
            v is Map &&
            v['colorBasic'] is Map &&
            (v['colorBasic'] as Map)['contrast'] == 1.8,
      ),
      isTrue,
    );
    _expectProgressUnchanged(d, segs, 'dissolve');
    await _expectTransitionParity(d, segs, 60);
    expect(_closes, _creates);
  });

  test('T4: only one side varying writes only that side', () async {
    final primaryOnly = _edit(_base(), _primaryLinear(30));
    var segs = (await _exportRecipe(primaryOnly))['segments'] as List;
    var trans = _transitionSegments(segs);
    expect(trans.any((seg) => seg['rasterEffectsFrames'] is List), isTrue);
    for (final seg in trans) {
      expect((seg['secondary'] as Map).containsKey('rasterEffectsFrames'), isFalse);
    }
    await _expectTransitionParity(primaryOnly, segs, 60);

    _exports.clear();
    final secondaryOnly = _edit(_base(), _secondaryLinear(30));
    segs = (await _exportRecipe(secondaryOnly))['segments'] as List;
    trans = _transitionSegments(segs);
    expect(
      trans.any(
        (seg) => (seg['secondary'] as Map)['rasterEffectsFrames'] is List,
      ),
      isTrue,
    );
    for (final seg in trans) {
      expect(seg.containsKey('rasterEffectsFrames'), isFalse);
    }
    await _expectTransitionParity(secondaryOnly, segs, 60);
  });

  test('T5: all 9 transition types carry both-side rasterEffectsFrames with unchanged progress', () async {
    for (final kind in _transitions().keys) {
      _exports.clear();
      final d = _edit(_base(kind: kind), [
        ..._primaryLinear(30),
        ..._secondaryLinear(30),
      ]);
      final recipe = await _exportRecipe(d);
      final segs = recipe['segments'] as List;
      final trans = _transitionSegments(segs);
      expect(trans, isNotEmpty, reason: kind);
      expect(
        trans.any((seg) => seg['rasterEffectsFrames'] is List),
        isTrue,
        reason: kind,
      );
      expect(
        trans.any(
          (seg) => (seg['secondary'] as Map)['rasterEffectsFrames'] is List,
        ),
        isTrue,
        reason: kind,
      );
      _expectProgressUnchanged(d, segs, kind);
      await _expectTransitionParity(d, segs, 60);
      expect(_closes, _creates, reason: kind);
    }
  });

  test('T6: raster unchanged inside window keeps static rasterEffects', () async {
    final outside = _edit(_base(), [
      _rkf('clip-a', 'crop', 0, 'left', .1, interpolation: 'hold'),
      _rkf('clip-a', 'crop', 3, 'left', .3, interpolation: 'hold'),
      _rkf('clip-b', 'colorBasic', 20, 'saturation', .4, interpolation: 'hold'),
      _rkf('clip-b', 'colorBasic', 29, 'saturation', .9, interpolation: 'hold'),
    ]);
    var segs = (await _exportRecipe(outside))['segments'] as List;
    for (final seg in _transitionSegments(segs)) {
      expect(seg.containsKey('rasterEffectsFrames'), isFalse);
      expect((seg['secondary'] as Map).containsKey('rasterEffectsFrames'), isFalse);
    }
    await _expectTransitionParity(outside, segs, 60);

    _exports.clear();
    final held = _edit(_base(), [
      _rkf('clip-a', 'crop', 8, 'top', .2, interpolation: 'hold'),
      _rkf('clip-a', 'crop', 9, 'top', .2, interpolation: 'hold'),
    ]);
    segs = (await _exportRecipe(held))['segments'] as List;
    for (final seg in _transitionSegments(segs)) {
      expect(seg.containsKey('rasterEffectsFrames'), isFalse);
    }
    await _expectTransitionParity(held, segs, 60);
  });

  test('T7: legacy hosts keep refusing varying transition raster honestly', () async {
    final d = _edit(_base(), _primaryLinear(30));
    for (final host in ['missing', 'false']) {
      _installHost(
        includeCapabilities: host != 'missing',
        linearRasterKeyframesV1: false,
      );
      final caught = await _caught(d);
      expect(
        caught,
        _code('WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED'),
        reason: host,
      );
      expect(_exports, isEmpty, reason: host);
      expect(_closes, _creates, reason: host);
    }
  });

  test('T8: guards do not regress (ordinary dense animation, legacy 32/64, RECIPE_LIMIT)', () async {
    var d = _edit(_fixture(clipFrames: 60), [
      _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
      _rkf('clip-a', 'colorBasic', 59, 'exposureStops', 1.5),
    ]);
    var segs = (await _exportRecipe(d))['segments'] as List;
    expect(segs, hasLength(1));
    expect((segs.single as Map)['rasterEffectsFrames'], hasLength(60));

    _installHost(linearRasterKeyframesV1: false);
    var caught = await _caught(d);
    expect(caught, _code('WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED'));
    expect(_exports, isEmpty);

    _installHost();
    const total = 32000;
    d = _edit(_fixture(clipFrames: total), [
      _rkf('clip-a', 'colorBasic', 0, 'exposureStops', -1.0),
      _rkf('clip-a', 'colorBasic', total - 1, 'exposureStops', 1.0),
      _rkf('clip-a', 'crop', 0, 'left', 0.0),
      _rkf('clip-a', 'crop', total - 1, 'left', 0.2),
    ]);
    caught = await _caught(d);
    expect(caught, _code('RECIPE_LIMIT'));
    expect(_exports, isEmpty);
    expect(_closes, _creates);
  });
}
