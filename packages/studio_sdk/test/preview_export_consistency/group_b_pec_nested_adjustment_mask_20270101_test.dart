import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        AnimatedPropertySchema,
        BezierKeyframe,
        ClipAdjustmentLayerSpec,
        ClipMotionMaskSpec,
        KeyframeEvaluator,
        extractClipAdjustmentLayersByClipId,
        extractClipMotionMasksByClipId,
        KeyframeInterpolation,
        KeyframeTrack,
        applyClipAdjustmentLayerToRgba8,
        blendClipAdjustmentLayerRgba8;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;
import 'package:test/test.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';

const _badCubeLut = 'TITLE "Broken"\nLUT_3D_SIZE 2\n0.0 0.0 0.0\n';

const _outerGrade = <String, dynamic>{'lift': -0.06, 'gain': 0.88};
const _adjMidGrade = <String, dynamic>{
  'lift': -0.04,
  'gain': 1.18,
  'saturation': 1.2,
};
const _badLutGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _badCubeLut},
};

SourcePreviewFrame _frame(int w, int h, Uint8List rgba) => SourcePreviewFrame({
  'width': w,
  'height': h,
  'rgba': rgba,
  'pts': '0',
  'startPts': '0',
  'timeBase': Q.of(1).toJson(),
  'packetsRead': 1,
});

Uint8List _solid(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

Uint8List _leftHalf(int w, int h, int r, int g, int b, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x < w ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = alpha;
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Independent recursive pixel oracle (PEC 2-c plan §3.4)
// ---------------------------------------------------------------------------

Map<String, double> _tfParams({
  double translateX = 0,
  double translateY = 0,
  double scaleX = 1,
  double scaleY = 1,
  double rotationDeg = 0,
  double anchorX = 0.5,
  double anchorY = 0.5,
}) => <String, double>{
  'translateX': translateX,
  'translateY': translateY,
  'scaleX': scaleX,
  'scaleY': scaleY,
  'rotationDeg': rotationDeg,
  'anchorX': anchorX,
  'anchorY': anchorY,
};


Map<String, dynamic> _range(Q start, Q dur) => {
  'start': start.toJson(),
  'duration': dur.toJson(),
};

Map<String, dynamic> _gapJson(String id, String trackId, Q start, Q dur) => {
  'id': id,
  'trackId': trackId,
  'timelineRange': _range(start, dur),
};

Map<String, dynamic> _clipJson(
  String id,
  String trackId, {
  Q? start,
  required Q dur,
  Q? sourceStart,
  String sourceKind = 'asset',
  String? sourceId,
  bool enabled = true,
  Q? linearRate,
}) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': enabled,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': id,
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': {
    'id': sourceId ?? _assetId,
    'kind': sourceKind,
    'streamId': sourceKind == 'asset' ? _streamId : null,
    'version': '1',
  },
  'sourceRange': _range(sourceStart ?? Q.of(0), dur * (linearRate ?? Q.of(1))),
  'timeMap': {'kind': 'linear', 'rate': (linearRate ?? Q.of(1)).toJson()},
  'timelineRange': _range(start ?? Q.of(0), dur),
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _videoTrackJson(
  String id,
  int order,
  String sequenceId,
  List<Map<String, dynamic>> items, {
  bool muted = false,
}) => {
  'busId': null,
  'id': id,
  'items': items,
  'kind': 'video',
  'locked': false,
  'muted': muted,
  'name': 'Video ${order + 1}',
  'order': order,
  'sequenceId': sequenceId,
  'solo': false,
  'syncLock': true,
  'targeted': order == 0,
};

Map<String, dynamic> _sequenceJson({
  required String id,
  required List<num> background,
  required Q duration,
  required int fpsNum,
  required int fpsDen,
  required List<Map<String, dynamic>> tracks,
  int canvasW = 8,
  int canvasH = 8,
}) => {
  'backgroundRGBA': background,
  'canvas': {
    'height': canvasH,
    'pixelAspect': {'d': 1, 'n': '1'},
    'width': canvasW,
  },
  'duration': duration.toJson(),
  'frameRate': {'d': fpsDen, 'n': fpsNum},
  'id': id,
  'markerIds': <String>[],
  'masterBusId': 'bus-master',
  'name': id,
  'outputColor': 'rec709',
  'sampleRate': 48000,
  'tracks': tracks,
  'version': '1',
  'workingColor': 'linear-rec709',
};

Map<String, dynamic> _buildMultiSeqJson({
  required List<Map<String, dynamic>> sequences,
  String rootSequenceId = 'sequence-main',
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) => <String, dynamic>{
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
          'duration': Q.of(60).toJson(),
          'height': canvasH,
          'id': _streamId,
          'nominalFrameRate': {'d': fpsDen, 'n': fpsNum},
          'pixelFormat': 'yuv420p',
          'profile': null,
          'rotationDeg': 0,
          'sampleRate': null,
          'startPTS': '0',
          'timeBase': {'d': 15360, 'n': '1'},
          'type': 'video',
          'variableFrameRate': false,
          'width': canvasW,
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
      'bytes': '91961',
      'hash': _hash,
      'mime': 'application/octet-stream',
      'packagePath': 'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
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
  'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
  'projectId': 'gb1-pec-recursive-compound-fixture',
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
  'rootSequenceId': rootSequenceId,
  'scenes': <dynamic>[],
  'schemaVersion': '2.0.0',
  'scripts': <dynamic>[],
  'selectionGroups': <dynamic>[],
  'sequences': sequences,
  'shots': <dynamic>[],
  'title': 'GB1 PEC Recursive Compound Fixture',
  'transitions': <dynamic>[],
};

ProjectDocument _buildMultiSeqDoc({
  required List<Map<String, dynamic>> sequences,
  String rootSequenceId = 'sequence-main',
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) => ProjectDocument.fromJson(
  _buildMultiSeqJson(
    sequences: sequences,
    rootSequenceId: rootSequenceId,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    canvasW: canvasW,
    canvasH: canvasH,
  ),
);

ProjectDocument _opacity(
  ProjectDocument doc,
  String clipId,
  Q at,
  double value,
) {
  final json = doc.toJson();
  final fxId = 'fx-op-$clipId';
  (json['effects'] as List).add({
    'enabled': true,
    'id': fxId,
    'keyframes': [
      {
        'id': '$fxId-k0',
        'param': 'value',
        'localTime': at.toJson(),
        'value': value,
        'interpolation': 'linear',
        'easing': null,
      },
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {'value': value},
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': 'opacity',
    'version': '1',
  });
  for (final seq in json['sequences'] as List) {
    for (final tr in (seq as Map)['tracks'] as List) {
      for (final c in (tr as Map)['items'] as List) {
        if ((c as Map)['id'] == clipId) {
          c['effectIds'] = [...(c['effectIds'] as List), fxId];
        }
      }
    }
  }
  return ProjectDocument.fromJson(json);
}

ProjectDocument _transform(
  ProjectDocument doc,
  String clipId, {
  double translateX = 0,
  double translateY = 0,
  double scaleX = 1,
  double scaleY = 1,
  double rotationDeg = 0,
  double anchorX = 0.5,
  double anchorY = 0.5,
  bool enabled = true,
  List<({String param, Q localTime, double value, String interpolation})>?
      keyframes,
}) {
  final json = doc.toJson();
  final fxId = 'fx-tf-$clipId';
  final kfs = <Map<String, dynamic>>[];
  if (keyframes != null) {
    for (var i = 0; i < keyframes.length; i++) {
      final k = keyframes[i];
      kfs.add({
        'id': '$fxId-k$i',
        'param': k.param,
        'localTime': k.localTime.toJson(),
        'value': k.value,
        'interpolation': k.interpolation,
        'easing': null,
      });
    }
  }
  (json['effects'] as List).add({
    'enabled': enabled,
    'id': fxId,
    'keyframes': kfs,
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {
      ...identityTransform2d,
      'translateX': translateX,
      'translateY': translateY,
      'scaleX': scaleX,
      'scaleY': scaleY,
      'rotationDeg': rotationDeg,
      'anchorX': anchorX,
      'anchorY': anchorY,
    },
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': 'transform2d',
    'version': '1',
  });
  for (final seq in json['sequences'] as List) {
    for (final tr in (seq as Map)['tracks'] as List) {
      for (final c in (tr as Map)['items'] as List) {
        if ((c as Map)['id'] == clipId) {
          c['effectIds'] = [...(c['effectIds'] as List), fxId];
        }
      }
    }
  }
  return ProjectDocument.fromJson(json);
}

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? masks,
  Map<String, Map<String, dynamic>>? retimes,
  Map<String, dynamic>? fixedProjectJson,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipColorGradesByClipId: grades,
  clipMotionMasksByClipId: masks,
  clipAdjustmentLayersByClipId: adjustments,
  clipRetimeByClipId: retimes,
);

/// Recursive isolated-leaf sampler that also records each isolated document
/// JSON so tests can assert container transforms are stripped while leaf
/// transforms remain intact.
class _TransformTestSampler {
  _TransformTestSampler(
    this.leafFrames, {
    this.fallbackW = 8,
    this.fallbackH = 8,
  });

  final Map<String, ({int w, int h, Uint8List rgba})> leafFrames;
  final int fallbackW;
  final int fallbackH;
  int previewCalls = 0;
  int layerCalls = 0;
  final sampledLeafIds = <String>[];
  final sampledLayerDocs = <Map<String, dynamic>>[];

  int get totalCalls => previewCalls + layerCalls;

  Map<String, dynamic>? _findLeafClip(Map<String, dynamic> docJson) {
    final seqById = <String, Map<String, dynamic>>{};
    for (final s in (docJson['sequences'] as List)) {
      final m = Map<String, dynamic>.from(s as Map);
      seqById[m['id'] as String] = m;
    }
    var curSeqId = docJson['rootSequenceId'] as String;
    final visited = <String>{};
    while (visited.add(curSeqId)) {
      final seq = seqById[curSeqId];
      if (seq == null) return null;
      Map<String, dynamic>? foundClip;
      for (final tr in (seq['tracks'] as List)) {
        final tm = tr as Map;
        if (tm['kind'] != 'video') continue;
        for (final it in (tm['items'] as List)) {
          final cm = it as Map;
          if (cm['source'] != null) {
            foundClip = Map<String, dynamic>.from(cm);
            break;
          }
        }
        if (foundClip != null) break;
      }
      if (foundClip == null) return null;
      final src = foundClip['source'] as Map;
      if (src['kind'] == 'sequence') {
        curSeqId = src['id'] as String;
        continue;
      }
      return foundClip;
    }
    return null;
  }

  Future<SourcePreviewFrame> preview(ProjectDocument doc, Q time) async {
    previewCalls++;
    return _frame(
      fallbackW,
      fallbackH,
      _solid(fallbackW, fallbackH, 10, 20, 30),
    );
  }

  Future<SourcePreviewFrame> layer(ProjectDocument doc, Q time) async {
    layerCalls++;
    final json = doc.toJson();
    final clip = _findLeafClip(json);
    final clipId = clip?['id'] as String?;
    if (clipId != 'root-base') sampledLayerDocs.add(json);
    if (clipId != null) sampledLeafIds.add(clipId);
    final entry = clipId != null ? leafFrames[clipId] : null;
    if (entry != null) {
      return _frame(entry.w, entry.h, Uint8List.fromList(entry.rgba));
    }
    return _frame(
      fallbackW,
      fallbackH,
      _solid(fallbackW, fallbackH, 0, 0, 0, 0),
    );
  }
}

Future<({Uint8List preview, Uint8List export})> _renderPair({
  required ProjectDocument doc,
  required _TransformTestSampler sampler,
  required int frameIndex,
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? masks,
  Map<String, Map<String, dynamic>>? retimes,
}) async {
  final beforeJson = jsonEncode(doc.toJson());
  final src = S1NativeCpuFrameSource(
    liveDocument: () => doc,
    previewDocumentAt: sampler.preview,
    previewLayerDocumentAt: sampler.layer,
  );
  final previewOut = await src(
    ProgramCompositorInput(
      snapshot: _snapshot(
        grades: grades,
        adjustments: adjustments,
        masks: masks,
        retimes: retimes,
      ),
      deliveryFrameIndex: frameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  final exportOut = await src(
    ProgramCompositorInput(
      snapshot: _snapshot(
        grades: grades,
        adjustments: adjustments,
        masks: masks,
        retimes: retimes,
        fixedProjectJson: doc.toJson(),
      ),
      deliveryFrameIndex: frameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  expect(
    jsonEncode(doc.toJson()),
    beforeJson,
    reason: 'doc must stay immutable',
  );
  expect(exportOut.width, previewOut.width);
  expect(exportOut.height, previewOut.height);
  expect(
    exportOut.rgba,
    orderedEquals(previewOut.rgba),
    reason: 'preview/export 0-LSB',
  );
  return (preview: previewOut.rgba, export: exportOut.rgba);
}

ProjectDocument _base3LevelDoc({
  required bool multiTrack,
  List<num> rootBg = const [0, 0, 0, 1],
  List<num> midBg = const [0.1, 0.2, 0.5, 1.0],
  List<num> grandBg = const [0.2, 0.7, 0.4, 0.5],
  int canvasW = 8,
  int canvasH = 8,
  int fpsNum = 10,
  int fpsDen = 1,
  Q? outerTimelineStart,
  Q? outerDuration,
  Q? outerSourceStart,
  bool addGrandAdj = false,
  bool addMidAdj = false,
  bool addRootAdj = false,
}) {
  final dur = Q.of(4);
  final rootTracks = <Map<String, dynamic>>[
    if (multiTrack)
      _videoTrackJson('vt-root-base', 0, 'sequence-main', [
        _clipJson('root-base', 'vt-root-base', dur: dur),
      ]),
    _videoTrackJson('vt-root-nest', multiTrack ? 1 : 0, 'sequence-main', [
      _clipJson(
        'nest-outer',
        'vt-root-nest',
        start: outerTimelineStart ?? Q.of(0),
        dur: outerDuration ?? dur,
        sourceStart: outerSourceStart ?? Q.of(0),
        sourceKind: 'sequence',
        sourceId: 'seq-mid',
      ),
      if ((outerTimelineStart ?? Q.of(0)) + (outerDuration ?? dur) < dur)
        _gapJson(
          'gap-root-nest',
          'vt-root-nest',
          (outerTimelineStart ?? Q.of(0)) + (outerDuration ?? dur),
          dur - ((outerTimelineStart ?? Q.of(0)) + (outerDuration ?? dur)),
        ),
    ]),
    if (addRootAdj)
      _videoTrackJson('vt-root-adj', multiTrack ? 2 : 1, 'sequence-main', [
        _clipJson('adj-root', 'vt-root-adj', dur: dur),
      ]),
  ];
  final midTracks = <Map<String, dynamic>>[
    _videoTrackJson('vt-mid-0', 0, 'seq-mid', [
      _clipJson('leaf-mid-sib', 'vt-mid-0', dur: dur),
    ]),
    _videoTrackJson('vt-mid-1', 1, 'seq-mid', [
      _clipJson(
        'nest-inner',
        'vt-mid-1',
        dur: dur,
        sourceKind: 'sequence',
        sourceId: 'seq-grand',
      ),
    ]),
    if (addMidAdj)
      _videoTrackJson('vt-mid-2', 2, 'seq-mid', [
        _clipJson('adj-mid', 'vt-mid-2', dur: dur),
      ]),
  ];
  final grandTracks = <Map<String, dynamic>>[
    _videoTrackJson('vt-grand-0', 0, 'seq-grand', [
      _clipJson('leaf-v1', 'vt-grand-0', dur: dur),
    ]),
    _videoTrackJson('vt-grand-1', 1, 'seq-grand', [
      _clipJson('leaf-v2', 'vt-grand-1', dur: dur),
    ]),
    if (addGrandAdj)
      _videoTrackJson('vt-grand-2', 2, 'seq-grand', [
        _clipJson('adj-grand', 'vt-grand-2', dur: dur),
      ]),
  ];
  return _buildMultiSeqDoc(
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    canvasW: canvasW,
    canvasH: canvasH,
    sequences: [
      _sequenceJson(
        id: 'sequence-main',
        background: rootBg,
        duration: dur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        canvasW: canvasW,
        canvasH: canvasH,
        tracks: rootTracks,
      ),
      _sequenceJson(
        id: 'seq-mid',
        background: midBg,
        duration: dur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        canvasW: canvasW,
        canvasH: canvasH,
        tracks: midTracks,
      ),
      _sequenceJson(
        id: 'seq-grand',
        background: grandBg,
        duration: dur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        canvasW: canvasW,
        canvasH: canvasH,
        tracks: grandTracks,
      ),
    ],
  );
}

Map<String, dynamic> _trackJson(
  String property,
  double v0,
  double v1, {
  double t0 = 0.0,
  double t1 = 1.0,
  KeyframeInterpolation interpolation = KeyframeInterpolation.linear,
}) => KeyframeTrack(
  property: property,
  schema: AnimatedPropertySchema.registered(property),
  keys: [
    BezierKeyframe(time: t0, value: v0, interpolation: interpolation),
    BezierKeyframe(time: t1, value: v1, interpolation: interpolation),
  ],
).toJson();

ProjectDocument _editDoc(
  ProjectDocument doc,
  void Function(Map<String, dynamic> json) fn,
) {
  final j = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
  fn(j);
  return ProjectDocument.fromJson(j);
}

Map _seq(Map j, String id) =>
    (j['sequences'] as List).cast<Map>().firstWhere((s) => s['id'] == id);

Map _track(Map j, String id) {
  for (final s in j['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      if ((t as Map)['id'] == id) return t;
    }
  }
  throw StateError('missing track $id');
}

Map _clip(Map j, String id) {
  for (final s in j['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if ((c as Map)['id'] == id) return c;
      }
    }
  }
  throw StateError('missing clip $id');
}

void _setRange(Map c, int start, int end) {
  c['timelineRange'] = _range(Q.of(start), Q.of(end - start));
  c['sourceRange'] = _range(Q.of(0), Q.of(end - start));
}

void _clipInterval(Map j, String id, int start, int end) {
  final c = _clip(j, id);
  _setRange(c, start, end);
  final trackId = c['trackId'] as String;
  final t = _track(j, trackId);
  t['items'] = <dynamic>[
    if (start > 0) _gapJson('$id-gap-a', trackId, Q.of(0), Q.of(start)),
    c,
    if (end < 4) _gapJson('$id-gap-b', trackId, Q.of(end), Q.of(4 - end)),
  ];
}

const _uniform = <num>[80 / 255, 100 / 255, 120 / 255, 1];

ProjectDocument _doc(
  bool multi, {
  int w = 8,
  int h = 8,
  bool grand = true,
  bool mid = false,
  bool root = false,
  Q? outerSourceStart,
}) => _base3LevelDoc(
  multiTrack: multi,
  midBg: _uniform,
  grandBg: _uniform,
  canvasW: w,
  canvasH: h,
  addGrandAdj: grand,
  addMidAdj: mid,
  addRootAdj: root,
  outerSourceStart: outerSourceStart,
);

_TransformTestSampler _sampler({
  int w = 8,
  int h = 8,
  Map<String, Uint8List> custom = const {},
}) {
  final frames = <String, ({int w, int h, Uint8List rgba})>{};
  for (final id in ['root-base', 'leaf-mid-sib', 'leaf-v1', 'leaf-v2', 'overlay']) {
    frames[id] = (
      w: w,
      h: h,
      rgba: custom[id] ?? _solid(w, h, 80, 100, 120),
    );
  }
  return _TransformTestSampler(frames, fallbackW: w, fallbackH: h);
}

typedef _Cfg = Map<String, dynamic>;
typedef _Map2 = Map<String, Map<String, dynamic>>;

Future<Uint8List> _run(
  ProjectDocument doc, {
  _Map2? adj,
  _Map2? masks,
  _Map2? grades,
  _Map2? retimes,
  int frame = 3,
  int w = 8,
  int h = 8,
  Map<String, Uint8List> custom = const {},
}) async {
  final before = jsonEncode([adj, masks, grades, retimes]);
  final out = await _renderPair(
    doc: doc,
    sampler: _sampler(w: w, h: h, custom: custom),
    frameIndex: frame,
    adjustments: adj,
    masks: masks,
    grades: grades,
    retimes: retimes,
  );
  expect(jsonEncode([adj, masks, grades, retimes]), before);
  return out.preview;
}

_Cfg _adjCfg({
  String? mask = 'rectangle',
  double feather = 0,
  bool invert = false,
  double lift = 1.0,
  _Cfg? curve,
}) => <String, dynamic>{
  'adjustment': true,
  'lift': lift,
  'mask': ?mask,
  if (feather != 0) 'feather': feather,
  if (invert) 'maskInvert': true,
  'curve': ?curve,
};

double _lin(int c) {
  final s = c / 255.0;
  return s <= 0.04045 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
}

int _enc(double l) {
  if (l <= 0) return 0;
  if (l >= 1) return 255;
  return (255 *
          (l <= 0.0031308
              ? 12.92 * l
              : 1.055 * math.pow(l, 1 / 2.4) - 0.055))
      .round();
}

double _val(_Cfg? curve, String key, double fallback, double t) {
  if (curve == null || curve[key] == null) return fallback;
  final tr = KeyframeTrack.fromJson(Map<String, dynamic>.from(curve[key] as Map));
  return const KeyframeEvaluator().evaluate(tr, t);
}

double _shape(_Cfg? cfg, double u, double v) {
  if (cfg == null) return 1;
  final m = ClipMotionMaskSpec.fromProfessionalClipConfig(cfg).mask;
  if (m == null) return 1;
  if (cfg['mask'] == 'rectangle' &&
      (cfg['feather'] ?? 0) == 0) {
    final inside = u >= .25 && u <= .75 && v >= .25 && v <= .75;
    final hit = cfg['maskInvert'] == true ? !inside : inside;
    return hit ? 1 : 0;
  }
  return m.coverageAt(u, v).clamp(0.0, 1.0);
}

List<double> _inv(
  double x,
  double y,
  int w,
  int h, {
  required double tx,
  required double ty,
  required double sx,
  required double sy,
  required double rot,
  required double anchorX,
  required double anchorY,
}) {
  final ax = anchorX * w;
  final ay = anchorY * h;
  final r = rot * math.pi / 180;
  final dx = x - tx - ax;
  final dy = y - ty - ay;
  return [
    (math.cos(r) * dx + math.sin(r) * dy) / sx + ax,
    (-math.sin(r) * dx + math.cos(r) * dy) / sy + ay,
  ];
}

Uint8List _expectAdjustment(
  Uint8List base, {
  int w = 8,
  int h = 8,
  required _Cfg adj,
  _Cfg? motion,
  _Cfg? grade,
  Map<String, double>? tf,
  double t = .3,
  double layerOpacity = 1,
}) {
  final a = ClipAdjustmentLayerSpec.fromProfessionalClipConfig(adj);
  final cov = List<double>.filled(w * h, 0);
  final mc = motion?['curve'] == null
      ? null
      : Map<String, dynamic>.from(motion!['curve'] as Map);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var p = <double>[x + .5, y + .5];
      if (tf != null) {
        p = _inv(p[0], p[1], w, h,
            tx: tf['translateX']!,
            ty: tf['translateY']!,
            sx: tf['scaleX']!,
            sy: tf['scaleY']!,
            rot: tf['rotationDeg']!,
            anchorX: tf['anchorX']!,
            anchorY: tf['anchorY']!);
        for (var k = 0; k < 2; k++) {
          final q = p[k] - .5;
          if ((q - q.roundToDouble()).abs() < 1e-9) {
            p[k] = q.roundToDouble() + .5;
          }
        }
      }
      if (p[0] < 0 || p[0] >= w || p[1] < 0 || p[1] >= h) continue;
      if (mc != null) {
        final px = _val(mc, 'position.x', 0, t);
        final py = _val(mc, 'position.y', 0, t);
        final sx = _val(mc, 'scale.x', 1, t);
        final sy = _val(mc, 'scale.y', 1, t);
        final rot = _val(mc, 'rotation', 0, t);
        final moving = px.abs() > 1e-9 ||
            py.abs() > 1e-9 ||
            (sx - 1).abs() > 1e-9 ||
            (sy - 1).abs() > 1e-9 ||
            rot.abs() > 1e-9;
        if (moving) {
          if (sx.abs() < 1e-6 || sy.abs() < 1e-6) continue;
          p = _inv(p[0], p[1], w, h,
              tx: px * w,
              ty: py * h,
              sx: sx,
              sy: sy,
              rot: rot,
              anchorX: _val(mc, 'anchor.x', .5, t),
              anchorY: _val(mc, 'anchor.y', .5, t));
        }
      }
      if (p[0] < 0 || p[0] >= w || p[1] < 0 || p[1] >= h) continue;
      final u = p[0] / w;
      final v = p[1] / h;
      final l = _val(mc, 'crop.left', 0, t);
      final r = _val(mc, 'crop.right', 0, t);
      final top = _val(mc, 'crop.top', 0, t);
      final b = _val(mc, 'crop.bottom', 0, t);
      if (mc != null &&
          (l + r >= 1 ||
              top + b >= 1 ||
              u < l ||
              u > 1 - r ||
              v < top ||
              v > 1 - b)) {
        continue;
      }
      var c = _shape(adj, u, v);
      if (motion != null) {
        final sameShape = motion['mask'] == adj['mask'] &&
            (motion['feather'] ?? 0) == (adj['feather'] ?? 0) &&
            (motion['maskInvert'] ?? false) == (adj['maskInvert'] ?? false);
        if (!sameShape) c *= _shape(motion, u, v);
        final ac = adj['curve'];
        if (mc != null &&
            mc['opacity'] != null &&
            !(ac is Map && jsonEncode(ac['opacity']) == jsonEncode(mc['opacity']))) {
          c *= _val(mc, 'opacity', 1, t).clamp(0.0, 1.0);
        }
      }
      cov[y * w + x] = c.clamp(0.0, 1.0);
    }
  }

  var current = Uint8List.fromList(base);
  final intensity = a.evaluateIntensity(t);
  if (grade != null) {
    final g = Map<String, dynamic>.from(grade);
    if (a.exposureStops.abs() > 1e-9) g.remove('lift');
    final target = applyClipColorGradeToRgba8(
      base,
      ClipColorGradeSpec.fromProfessionalClipConfig(g),
    );
    for (var i = 0; i < w * h; i++) {
      final weight = (intensity * layerOpacity * cov[i]).clamp(0.0, 1.0);
      if (weight <= 1e-9) continue;
      for (var k = 0; k < 3; k++) {
        final o = i * 4 + k;
        current[o] = weight >= 1 - 1e-9
            ? target[o]
            : (base[o] * (1 - weight) + target[o] * weight)
                .round()
                .clamp(0, 255);
      }
    }
  }
  if (a.exposureStops.abs() > 1e-9) {
    for (var i = 0; i < w * h; i++) {
      final stops = a.exposureStops * intensity * layerOpacity * cov[i];
      if (stops.abs() <= 1e-9) continue;
      final gain = math.pow(2.0, stops).toDouble();
      for (var k = 0; k < 3; k++) {
        final o = i * 4 + k;
        current[o] = _enc(_lin(current[o]) * gain);
      }
    }
  }
  return current;
}

List<int> _px(Uint8List rgba, int x, int y, [int w = 8]) {
  final i = (y * w + x) * 4;
  return rgba.sublist(i, i + 4);
}

_Cfg _const(String key, double v) => {
  key: _trackJson(key, v, v),
};

void _addTrack(
  Map j,
  String seq,
  String id,
  int order,
  String clipId, {
  bool compound = false,
  String child = 'seq-mid',
}) {
  (_seq(j, seq)['tracks'] as List).add(
    _videoTrackJson(id, order, seq, [
      _clipJson(
        clipId,
        id,
        dur: Q.of(4),
        sourceKind: compound ? 'sequence' : 'asset',
        sourceId: compound ? child : null,
      ),
    ]),
  );
}

Future<void> _expectError(
  ProjectDocument doc,
  Object code, {
  _Map2? adj,
  _Map2? masks,
  _Map2? grades,
  _Map2? retimes,
  Map<String, dynamic>? fixed,
  List<int> frames = const [3],
  bool fixedOnly = false,
}) async {
  for (final fixedExport in (fixedOnly ? [true] : [false, true])) {
    final sampler = _sampler();
    final src = S1NativeCpuFrameSource(
      liveDocument: () => doc,
      previewDocumentAt: sampler.preview,
      previewLayerDocumentAt: sampler.layer,
    );
    await expectLater(
      src(ProgramCompositorInput(
        snapshot: _snapshot(
          grades: grades,
          adjustments: adj,
          masks: masks,
          retimes: retimes,
          fixedProjectJson: fixedExport ? (fixed ?? doc.toJson()) : null,
        ),
        deliveryFrameIndex: frames.first,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      )),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', code)),
    );
    expect(sampler.totalCalls, 0);
  }
}

void main() {
  const shapes = ['linear', 'rectangle', 'circle', 'ellipse', 'star', 'polygon'];

  test('T1: identity configurations preserve existing output', () async {
    for (final multi in [false, true]) {
      final d = _doc(multi);
      final plain = {'adj-grand': _adjCfg(mask: null)};
      final baseline = await _run(d, adj: plain);
      expect(await _run(d, adj: {'adj-grand': _adjCfg(mask: 'none')}),
          orderedEquals(baseline));
      expect(
        await _run(d, adj: plain, masks: {
          'adj-grand': {
            'curve': {
              'audio.gainDb': {
                'property': 'audio.gainDb',
                'keys': [
                  {'time': 0.0, 'value': -6.0},
                ],
              },
            },
          },
        }),
        orderedEquals(baseline),
      );
      expect(await _run(_transform(d, 'adj-grand', anchorX: .2), adj: plain),
          orderedEquals(baseline));
      expect(
        await _run(_transform(d, 'adj-grand', translateX: 3, enabled: false),
            adj: plain),
        orderedEquals(baseline),
      );
    }
    final rd = _doc(true, grand: false, root: true);
    final grades = {'nest-outer': Map<String, dynamic>.from(_outerGrade)};
    expect(
      await _run(_transform(rd, 'adj-root', anchorX: .3),
          adj: {'adj-root': _adjCfg(mask: 'none')},
          grades: grades,
          masks: {'adj-root': {'mask': 'none'}}),
      orderedEquals(await _run(rd,
          adj: {'adj-root': _adjCfg(mask: null)}, grades: grades)),
    );
    final ordinary = _editDoc(rd, (j) {
      j['sequences'][0]['tracks'] = [
        _videoTrackJson('vt-root-base', 0, 'sequence-main', [
          _clipJson('root-base', 'vt-root-base', dur: Q.of(4)),
        ]),
        _videoTrackJson('vt-root-adj', 1, 'sequence-main', [
          _clipJson('adj-root', 'vt-root-adj', dur: Q.of(4)),
        ]),
      ];
    });
    final masked = await _run(ordinary, adj: {'adj-root': _adjCfg()});
    expect(_px(masked, 0, 0), [80, 100, 120, 255]);
    expect(_px(masked, 3, 3), isNot(orderedEquals([80, 100, 120, 255])));
  });

  for (final multi in [false, true]) {
    test('T2: six shapes, feather, invert, grade and opacity (multi=$multi)', () async {
      for (final id in ['adj-grand', 'adj-mid']) {
        final d = _doc(multi, grand: id == 'adj-grand', mid: id == 'adj-mid');
        final control = await _run(d, adj: {id: _adjCfg(mask: null, lift: 0)});
        final half = _opacity(d, id, Q.of(0), .5);
        for (final shape in shapes) {
          for (final feather in [0.0, .2]) {
            for (final invert in [false, true]) {
              final cfg = _adjCfg(mask: shape, feather: feather, invert: invert);
              expect(
                await _run(half, adj: {id: cfg}),
                orderedEquals(_expectAdjustment(control, adj: cfg, layerOpacity: .5)),
              );
            }
          }
        }
        for (final lift in [0.0, .8]) {
          final cfg = _adjCfg(mask: 'circle', feather: .2, lift: lift);
          expect(
            await _run(d, adj: {id: cfg}, grades: {id: _adjMidGrade}),
            orderedEquals(_expectAdjustment(control, adj: cfg, grade: _adjMidGrade)),
          );
        }
      }

      final d = _editDoc(_doc(multi), (j) {
        _addTrack(j, 'seq-grand', 'vt-grand-overlay', 3, 'overlay');
      });
      final custom = {'overlay': _leftHalf(8, 8, 200, 30, 40)};
      final control = await _run(d,
          adj: {'adj-grand': _adjCfg(mask: null, lift: 0)}, custom: custom);
      final actual = await _run(d, adj: {'adj-grand': _adjCfg()}, custom: custom);
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 4; x++) {
          expect(_px(actual, x, y), _px(control, x, y));
        }
      }
      expect(_px(actual, 4, 3), isNot(orderedEquals(_px(control, 4, 3))));
      expect(_px(actual, 7, 7), _px(control, 7, 7));
    });

    test('T3: inner backgrounds and parent container (multi=$multi)', () async {
      for (final alpha in [0.0, .5, 1.0]) {
        final d = _base3LevelDoc(
          multiTrack: multi,
          midBg: [0, 0, 0, 0],
          grandBg: [80 / 255, 100 / 255, 120 / 255, alpha],
          addGrandAdj: true,
          addMidAdj: true,
        );
        final custom = {
          'leaf-v1': _leftHalf(8, 8, 80, 100, 120),
          'leaf-v2': _solid(8, 8, 0, 0, 0, 0),
          'leaf-mid-sib': _solid(8, 8, 0, 0, 0, 0),
        };
        final control = await _run(d,
            adj: {'adj-grand': _adjCfg(mask: null, lift: 0)}, custom: custom);
        final actual = await _run(d, adj: {
          'adj-grand': _adjCfg(mask: 'rectangle', feather: .2),
          'adj-mid': _adjCfg(mask: 'circle'),
        }, custom: custom);
        expect(actual, isNot(orderedEquals(control)));
        expect(_px(actual, 0, 0), _px(control, 0, 0));
        if (alpha == 0) {
          for (var y = 0; y < 8; y++) {
            for (var x = 4; x < 8; x++) {
              expect(_px(actual, x, y), _px(control, x, y));
            }
          }
        }
      }

      final d = _transform(_doc(multi, mid: true), 'nest-inner', translateX: 2);
      final grades = {'nest-outer': _outerGrade};
      final masks = <String, Map<String, dynamic>>{
        'nest-inner': {'mask': 'rectangle'},
      };
      final control = await _run(d,
          adj: {'adj-grand': _adjCfg(mask: null, lift: 0)},
          grades: grades, masks: masks);
      final full = await _run(d,
          adj: {'adj-grand': _adjCfg(mask: null)},
          grades: grades, masks: masks);
      final inner = await _run(d,
          adj: {'adj-grand': _adjCfg()},
          grades: grades, masks: masks);
      // Container rectangle covers x=2..5, then translateX 2 moves it to x=4..7.
      // The inner adjustment is applied before the container mask and transform,
      // so its masked result moves with the container.
      for (final x in [4, 5, 6, 7]) {
        expect(_px(inner, x, 3), _px(full, x, 3));
      }
      for (final x in [0, 1, 2, 3]) {
        expect(_px(inner, x, 3), _px(control, x, 3));
      }

      final parent = await _run(d, adj: {
        'adj-grand': _adjCfg(),
        'adj-mid': _adjCfg(lift: -.5),
      }, grades: grades);
      final parentOnly = await _run(d, adj: {
        'adj-grand': _adjCfg(mask: null, lift: 0),
        'adj-mid': _adjCfg(lift: -.5),
      }, grades: grades);
      final bothFull = await _run(d, adj: {
        'adj-grand': _adjCfg(mask: null),
        'adj-mid': _adjCfg(mask: null, lift: -.5),
      }, grades: grades);
      expect(_px(parent, 4, 3), _px(bothFull, 4, 3));
      expect(_px(parent, 3, 3), _px(parentOnly, 3, 3));
    });

    test('T4: adjustment transforms change coverage only (multi=$multi)', () async {
      for (final h in [8, 4]) {
        const w = 8;
        final d = _doc(multi, w: w, h: h);
        final pattern = Uint8List(w * h * 4);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final i = (y * w + x) * 4;
            pattern.setRange(i, i + 4,
                x < w ~/ 2 ? [80, 100, 120, 255] : [150, 60, 40, 255]);
          }
        }
        final transparent = _solid(w, h, 0, 0, 0, 0);
        final custom = {
          'leaf-v1': pattern,
          'leaf-v2': transparent,
          'leaf-mid-sib': transparent,
        };
        final control = await _run(d,
            adj: {'adj-grand': _adjCfg(mask: null, lift: 0)},
            w: w, h: h, custom: custom);
        final cases = <({ProjectDocument doc, Map<String, double> tf})>[
          (doc: _transform(d, 'adj-grand', translateX: 2),
              tf: _tfParams(translateX: 2)),
          (doc: _transform(d, 'adj-grand', scaleX: .5, scaleY: .5),
              tf: _tfParams(scaleX: .5, scaleY: .5)),
          (doc: _transform(d, 'adj-grand', rotationDeg: 90),
              tf: _tfParams(rotationDeg: 90)),
          (doc: _transform(d, 'adj-grand',
              translateX: 1, scaleX: .75, scaleY: 1.25,
              rotationDeg: 30, anchorX: .25, anchorY: .75),
              tf: _tfParams(translateX: 1, scaleX: .75, scaleY: 1.25,
                  rotationDeg: 30, anchorX: .25, anchorY: .75)),
        ];
        for (final c in cases) {
          for (final cfg in [
            _adjCfg(mask: null),
            _adjCfg(),
            _adjCfg(invert: true),
            _adjCfg(mask: 'ellipse', feather: .2),
          ]) {
            expect(
              await _run(c.doc,
                  adj: {'adj-grand': cfg}, w: w, h: h, custom: custom),
              orderedEquals(_expectAdjustment(control,
                  w: w, h: h, adj: cfg, tf: c.tf)),
            );
          }
        }
      }
      final d = _doc(multi);
      expect(
        await _run(_transform(d, 'adj-grand', rotationDeg: 360),
            adj: {'adj-grand': _adjCfg(mask: null)}),
        orderedEquals(await _run(d, adj: {'adj-grand': _adjCfg(mask: null)})),
      );
    });

    test('T5: keyframes, source offset and half-open interval (multi=$multi)', () async {
      final d = _base3LevelDoc(
        multiTrack: multi,
        midBg: _uniform,
        grandBg: _uniform,
        addGrandAdj: true,
        outerSourceStart: Q.of(1),
        outerDuration: Q.of(3),
      );
      final control = await _run(d,
          adj: {'adj-grand': _adjCfg(mask: null, lift: 0)}, frame: 5);
      for (final interpolation in ['hold', 'linear']) {
        final td = _transform(d, 'adj-grand', keyframes: [
          (param: 'translateX', localTime: Q.of(0), value: -2.0,
              interpolation: interpolation),
          (param: 'translateX', localTime: Q.of(2), value: 2.0,
              interpolation: interpolation),
        ]);
        for (final frame in [0, 5, 10, 25]) {
          final local = (frame + 10) / 10;
          final tx = local >= 2
              ? 2.0
              : interpolation == 'hold'
                  ? -2.0
                  : -2 + 2 * local;
          final cfg = _adjCfg(mask: null);
          expect(
            await _run(td, adj: {'adj-grand': cfg}, frame: frame),
            orderedEquals(_expectAdjustment(control,
                adj: cfg, tf: _tfParams(translateX: tx), t: local)),
          );
        }
      }
      for (final interpolation in KeyframeInterpolation.values) {
        final motion = <String, dynamic>{
          'curve': {
            'position.x': _trackJson('position.x', -.25, .25,
                t0: 1, t1: 3, interpolation: interpolation),
            'scale.x': _trackJson('scale.x', .75, 1.25,
                t0: 1, t1: 3, interpolation: interpolation),
            'rotation': _trackJson('rotation', 0, 90,
                t0: 1, t1: 3, interpolation: interpolation),
            'crop.top': _trackJson('crop.top', 0, .25,
                t0: 1, t1: 3, interpolation: interpolation),
          },
        };
        final cfg = _adjCfg(mask: 'ellipse', feather: .1);
        expect(
          await _run(d, adj: {'adj-grand': cfg},
              masks: {'adj-grand': motion}, frame: 5),
          orderedEquals(_expectAdjustment(control,
              adj: cfg, motion: motion, t: 1.5)),
        );
      }
      final interval = _editDoc(_doc(multi), (j) {
        _clipInterval(j, 'adj-grand', 1, 3);
      });
      for (final frame in [9, 10, 29, 30]) {
        final actual = await _run(interval,
            adj: {'adj-grand': _adjCfg()},
            grades: {'nest-outer': _outerGrade}, frame: frame);
        final none = await _run(interval,
            grades: {'nest-outer': _outerGrade}, frame: frame);
        if (frame >= 10 && frame < 30) {
          expect(actual, isNot(orderedEquals(none)));
        } else {
          expect(actual, orderedEquals(none));
        }
      }
    });
  }

  test('T5: DAG instances evaluate adjustment at distinct local times', () async {
    final d = _editDoc(_doc(false, grand: true), (j) {
      final mid = _seq(j, 'seq-mid');
      final a = _clipJson('nest-dag-a', 'vt-m0', dur: Q.of(2),
          sourceStart: Q.of(0), sourceKind: 'sequence', sourceId: 'seq-grand');
      final b = _clipJson('nest-dag-b', 'vt-m1', dur: Q.of(2),
          sourceStart: Q.of(1), sourceKind: 'sequence', sourceId: 'seq-grand');
      mid['tracks'] = [
        _videoTrackJson('vt-m0', 0, 'seq-mid',
            [a, _gapJson('gap-m0', 'vt-m0', Q.of(2), Q.of(2))]),
        _videoTrackJson('vt-m1', 1, 'seq-mid',
            [b, _gapJson('gap-m1', 'vt-m1', Q.of(2), Q.of(2))]),
      ];
      _seq(j, 'seq-grand')['backgroundRGBA'] = [0, 0, 0, 0];
    });
    final transparent = _solid(8, 8, 0, 0, 0, 0);
    final custom = {
      'leaf-v2': transparent,
      'leaf-mid-sib': transparent,
    };
    // Split the two DAG instances spatially so both remain visible.
    final split = _transform(
      _transform(d, 'nest-dag-a', scaleX: .5, translateX: -2),
      'nest-dag-b',
      scaleX: .5,
      translateX: 2,
    );
    final cfg = _adjCfg(mask: null);
    final animated = _transform(split, 'adj-grand', keyframes: [
      (param: 'translateX', localTime: Q.of(0), value: 0.0,
          interpolation: 'hold'),
      (param: 'translateX', localTime: Q.of(1), value: 8.0,
          interpolation: 'hold'),
    ]);
    final control = await _run(split,
        adj: {'adj-grand': _adjCfg(mask: null, lift: 0)},
        custom: custom, frame: 5);
    final full = await _run(split,
        adj: {'adj-grand': cfg}, custom: custom, frame: 5);
    final actual = await _run(animated,
        adj: {'adj-grand': cfg}, custom: custom, frame: 5);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 3; x++) {
        expect(_px(actual, x, y), _px(full, x, y));
      }
      for (var x = 5; x < 8; x++) {
        expect(_px(actual, x, y), _px(control, x, y));
      }
    }
    expect(actual, isNot(orderedEquals(control)));
  });

  test('T6: root adjustment masks and transforms use root local time', () async {
    final d0 = _doc(true, grand: false, root: true);
    final d = _editDoc(d0, (j) => _clipInterval(j, 'adj-root', 1, 3));
    final control = await _run(d, adj: {'adj-root': _adjCfg(mask: null, lift: 0)},
        frame: 15);
    for (final cfg in [
      _adjCfg(),
      _adjCfg(mask: 'circle', feather: .2, invert: true),
    ]) {
      expect(
        await _run(d, adj: {'adj-root': cfg}, frame: 15),
        orderedEquals(_expectAdjustment(control, adj: cfg, t: .5)),
      );
    }
    final motion = <String, dynamic>{
      'curve': {
        ..._const('position.x', .25),
        ..._const('crop.left', .25),
      },
    };
    expect(
      await _run(d, adj: {'adj-root': _adjCfg()},
          masks: {'adj-root': motion}, frame: 15),
      orderedEquals(_expectAdjustment(control,
          adj: _adjCfg(), motion: motion, t: .5)),
    );
    for (final cfg in [_adjCfg(mask: null), _adjCfg(invert: true)]) {
      expect(
        await _run(_transform(d, 'adj-root', translateX: 2, scaleX: .5, scaleY: .5),
            adj: {'adj-root': cfg}, frame: 15),
        orderedEquals(_expectAdjustment(control, adj: cfg,
            tf: _tfParams(translateX: 2, scaleX: .5, scaleY: .5), t: .5)),
      );
    }
    for (final interpolation in ['hold', 'linear']) {
      final kd = _transform(d, 'adj-root', keyframes: [
        (param: 'translateX', localTime: Q.of(0), value: 0.0,
            interpolation: interpolation),
        (param: 'translateX', localTime: Q.of(1), value: 4.0,
            interpolation: interpolation),
      ]);
      final cfg = _adjCfg(mask: null);
      expect(
        await _run(kd, adj: {'adj-root': cfg}, frame: 15),
        orderedEquals(_expectAdjustment(control, adj: cfg,
            tf: _tfParams(translateX: interpolation == 'hold' ? 0 : 2), t: .5)),
      );
      for (final frame in [9, 30]) {
        expect(
          await _run(kd, adj: {'adj-root': cfg}, frame: frame),
          orderedEquals(await _run(kd, frame: frame)),
        );
      }
    }

    final overlayDoc = _editDoc(d, (j) {
      _addTrack(j, 'sequence-main', 'vt-overlay', 3, 'overlay');
    });
    final overlay = await _run(overlayDoc,
        adj: {'adj-root': _adjCfg()}, frame: 15,
        custom: {'overlay': _leftHalf(8, 8, 200, 30, 40)});
    expect(_px(overlay, 2, 3), [200, 30, 40, 255]);

    final below = _editDoc(_doc(true, grand: false, root: true), (j) {
      _track(j, 'vt-root-base')['order'] = 0;
      _track(j, 'vt-root-adj')['order'] = 1;
      _track(j, 'vt-root-nest')['order'] = 2;
      _seq(j, 'seq-mid')['tracks'] = [
        _videoTrackJson('vt-m0', 0, 'seq-mid', [
          _clipJson('leaf-mid-sib', 'vt-m0', dur: Q.of(4)),
        ]),
      ];
    });
    final halfLeaf = _leftHalf(8, 8, 20, 40, 200);
    final belowOut = await _run(below, adj: {'adj-root': _adjCfg()},
        custom: {'leaf-mid-sib': halfLeaf});
    expect(_px(belowOut, 3, 3), [20, 40, 200, 255]);
    expect(_px(belowOut, 4, 3), isNot(orderedEquals([80, 100, 120, 255])));
    expect(_px(belowOut, 7, 7), [80, 100, 120, 255]);

    // Ungraded compounds and the legacy depth-2 single-leaf path.
    expect(
      await _run(d0, adj: {'adj-root': _adjCfg()}),
      orderedEquals(_expectAdjustment(await _run(d0), adj: _adjCfg())),
    );
    final singleLeaf = _editDoc(d0, (j) {
      (_clip(j, 'nest-outer')['source'] as Map)['id'] = 'seq-grand';
      _seq(j, 'seq-grand')['backgroundRGBA'] = [0, 0, 0, 0];
      _seq(j, 'seq-grand')['tracks'] = [
        _videoTrackJson('vt-g0', 0, 'seq-grand', [
          _clipJson('leaf-v1', 'vt-g0', dur: Q.of(4)),
        ]),
      ];
    });
    expect(
      await _run(_transform(singleLeaf, 'adj-root', scaleX: .5, scaleY: .5),
          adj: {'adj-root': _adjCfg(mask: null)}),
      orderedEquals(_expectAdjustment(await _run(singleLeaf),
          adj: _adjCfg(mask: null), tf: _tfParams(scaleX: .5, scaleY: .5))),
    );
  });

  test('T7: product duplicate maps apply mask and opacity once', () async {
    for (final id in ['adj-grand', 'adj-mid', 'adj-root']) {
      final d = _doc(true,
          grand: id == 'adj-grand',
          mid: id == 'adj-mid',
          root: id == 'adj-root');
      final control = await _run(d, adj: {id: _adjCfg(mask: null, lift: 0)});
      for (final moving in [false, true]) {
        final curve = <String, dynamic>{
          'opacity': _trackJson('opacity', .5, .5),
          if (moving) 'position.x': _trackJson('position.x', .25, .25),
        };
        final cfg = _adjCfg(mask: 'circle', feather: .3, lift: .8, curve: curve);
        final professional = {id: cfg};
        final adj = extractClipAdjustmentLayersByClipId(professional)!;
        final masks = extractClipMotionMasksByClipId(professional)!;
        final both = await _run(d, adj: adj, masks: masks);
        expect(
          both,
          orderedEquals(_expectAdjustment(control,
              adj: cfg,
              motion: moving
                  ? {
                      'curve': {
                        'position.x': curve['position.x'],
                      },
                    }
                  : null)),
        );
        if (!moving) {
          expect(both, orderedEquals(await _run(d, adj: adj)));
        }
      }
    }
  });

  test('T8: distinct additional masks and opacity multiply coverage', () async {
    for (final id in ['adj-grand', 'adj-root']) {
      final d = _doc(true, grand: id == 'adj-grand', root: id == 'adj-root');
      final control = await _run(d, adj: {id: _adjCfg(mask: null, lift: 0)});
      final motions = <_Cfg>[
        {'mask': 'circle'},
        {'mask': 'rectangle', 'feather': .3},
        {'mask': 'rectangle', 'maskInvert': true},
        {
          'mask': 'ellipse',
          'curve': {'opacity': _trackJson('opacity', .4, .4)},
        },
      ];
      for (final cfg in [
        _adjCfg(curve: {'opacity': _trackJson('opacity', .8, .8)}),
        _adjCfg(mask: null),
      ]) {
        for (final m in motions) {
          expect(
            await _run(d, adj: {id: cfg}, masks: {id: m}),
            orderedEquals(_expectAdjustment(control, adj: cfg, motion: m)),
          );
        }
      }
    }
  });

  test('T9: repeated edits are deterministic and frozen export stays unchanged', () async {
    for (final id in ['adj-grand', 'adj-root']) {
      final docA = _doc(true, grand: id == 'adj-grand', root: id == 'adj-root');
      final docB = _transform(docA, id, translateX: 2);
      final adjA = {id: _adjCfg(mask: null)};
      final adjB = {id: _adjCfg(mask: 'circle')};
      var live = docA;
      final sampler = _sampler();
      final src = S1NativeCpuFrameSource(
        liveDocument: () => live,
        previewDocumentAt: sampler.preview,
        previewLayerDocumentAt: sampler.layer,
      );
      Future<Uint8List> frame(NormalizedTimelineSnapshot s) async =>
          (await src(ProgramCompositorInput(
            snapshot: s,
            deliveryFrameIndex: 3,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ))).rgba;
      final a1 = await frame(_snapshot(adjustments: adjA));
      live = docB;
      final b1 = await frame(_snapshot(adjustments: adjB));
      live = docA;
      final a2 = await frame(_snapshot(adjustments: adjA));
      live = docB;
      final b2 = await frame(_snapshot(adjustments: adjB));
      final frozen = _snapshot(adjustments: adjB, fixedProjectJson: docB.toJson());
      final before = jsonEncode(docB.toJson());
      live = docA;
      expect(a2, orderedEquals(a1));
      expect(b2, orderedEquals(b1));
      expect(b1, isNot(orderedEquals(a1)));
      expect(await frame(frozen), orderedEquals(b1));
      expect(jsonEncode(docB.toJson()), before);
    }
  });

  test('T10: malformed adjustments fail before any sampling', () async {
    for (final id in ['adj-grand', 'adj-root']) {
      final d = _doc(true, grand: id == 'adj-grand', root: id == 'adj-root');
      for (final bad in <Object>[
        'hexagon',
        7,
      ]) {
        await _expectError(d, 'CLIP_ADJUSTMENT_LAYER_INVALID',
            adj: {id: {'adjustment': true, 'lift': 1.0, 'mask': bad}});
        await _expectError(d, 'CLIP_MOTION_MASK_INVALID',
            adj: {id: _adjCfg()}, masks: {id: {'mask': bad}});
      }
      await _expectError(d, 'CLIP_ADJUSTMENT_LAYER_INVALID',
          adj: {id: {'adjustment': true, 'lift': 1.0, 'mask': 'circle', 'feather': 'bad'}});
      await _expectError(d, 'CLIP_MOTION_MASK_INVALID',
          adj: {id: _adjCfg()}, masks: {id: {'mask': 'circle', 'feather': 'bad'}});
      await _expectError(d, 'CLIP_ADJUSTMENT_LAYER_INVALID',
          adj: {id: {'adjustment': true, 'lift': 1.0, 'curve': 'bad'}});
      await _expectError(d, 'CLIP_MOTION_CURVE_INVALID',
          adj: {id: _adjCfg()}, masks: {id: {'curve': 'bad'}});

      Map<String, dynamic> badTransform(String key, Object value) {
        final j = jsonDecode(jsonEncode(_transform(d, id).toJson()))
            as Map<String, dynamic>;
        final e = (j['effects'] as List).cast<Map>().firstWhere(
            (e) => e['id'] == 'fx-tf-$id');
        (e['parameters'] as Map)[key] = value;
        return j;
      }
      for (final c in [
        // Schema rejects these parameter values while parsing fixedProjectJson,
        // before validateTransform2d can emit the semantic transform codes.
        (key: 'scaleX', value: 0.0, code: 'SCHEMA_UNION'),
        (key: 'anchorX', value: 2.0, code: 'SCHEMA_UNION'),
        (key: 'unknown', value: 1.0, code: 'SCHEMA_UNION'),
      ]) {
        await _expectError(d, c.code,
            adj: {id: _adjCfg()}, fixed: badTransform(c.key, c.value),
            fixedOnly: true);
      }
      final offFrame = jsonDecode(jsonEncode(_transform(d, id, keyframes: [
        (param: 'translateX', localTime: Q.of(0), value: 1.0,
            interpolation: 'linear'),
      ]).toJson())) as Map<String, dynamic>;
      final effect = (offFrame['effects'] as List).cast<Map>().firstWhere(
          (e) => e['id'] == 'fx-tf-$id');
      ((effect['keyframes'] as List).first as Map)['localTime'] =
          Q.of(1, 100).toJson();
      await _expectError(d, 'KEYFRAME_NOT_ON_FRAME',
          adj: {id: _adjCfg()}, fixed: offFrame, fixedOnly: true);

      final badGrade = {id: _badLutGrade};
      await _expectError(_opacity(d, id, Q.of(0), 0), 'CLIP_COLOR_GRADE_LUT_INVALID',
          adj: {id: _adjCfg()}, grades: badGrade);
      await _expectError(d, 'CLIP_COLOR_GRADE_LUT_INVALID',
          adj: {id: _adjCfg()},
          masks: {id: {'curve': _const('crop.left', 1)}},
          grades: badGrade);
      await _expectError(_transform(d, id, translateX: 100),
          'CLIP_COLOR_GRADE_LUT_INVALID',
          adj: {id: _adjCfg()}, grades: badGrade);
    }
  });

  test('T11: remaining unsupported cases fail and disabled adjustments are skipped', () async {
    final bottom = _editDoc(_doc(false), (j) {
      _track(j, 'vt-grand-2')['order'] = 0;
      _track(j, 'vt-grand-0')['order'] = 2;
    });
    await _expectError(bottom, 'UNSUPPORTED_EDIT_TECHNIQUE',
        adj: {'adj-grand': _adjCfg()});
    final d = _doc(true, root: false);
    await _expectError(d, 'UNSUPPORTED_EDIT_TECHNIQUE',
        adj: {'adj-grand': _adjCfg()},
        retimes: {'adj-grand': {'pecReverse': true}});
    final speed = _editDoc(d, (j) {
      final c = _clip(j, 'adj-grand');
      c['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      c['sourceRange'] = _range(Q.of(0), Q.of(8));
    });
    await _expectError(speed, 'UNSUPPORTED_EDIT_TECHNIQUE',
        adj: {'adj-grand': _adjCfg()});
    for (final id in ['leaf-v1', 'nest-inner', 'nest-outer']) {
      await _expectError(d, 'UNSUPPORTED_EDIT_TECHNIQUE',
          adj: {id: _adjCfg()}, grades: {'nest-outer': _outerGrade});
    }

    final root = _doc(true, grand: false, root: true);
    final pin = jsonDecode(jsonEncode(root.toJson())) as Map<String, dynamic>;
    (_clip(pin, 'nest-inner')['source'] as Map)['version'] = '0';
    await _expectError(root, anyOf(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED',
      'RESOURCE_BYTES_MISSING',
      'SOURCE_VERSION_MISSING',
    ), adj: {'adj-root': _adjCfg()}, fixed: pin, fixedOnly: true);

    final transition = _editDoc(root, (j) {
      _track(j, 'vt-root-adj')['items'] = [
        _clipJson('adj-a', 'vt-root-adj', dur: Q.of(2)),
        _clipJson('adj-b', 'vt-root-adj', start: Q.of(2),
            sourceStart: Q.of(2), dur: Q.of(2)),
      ];
      j['transitions'] = [
        {
          'id': 'tr-adj',
          'version': '1',
          'sequenceId': 'sequence-main',
          'trackId': 'vt-root-adj',
          'leftClipId': 'adj-a',
          'rightClipId': 'adj-b',
          'cut': Q.of(2).toJson(),
          'before': Q.of(1, 2).toJson(),
          'after': Q.of(1, 2).toJson(),
          'kind': 'dissolve',
          'curve': 'linear',
          'missingHandlePolicy': 'reject',
          'enabled': true,
        },
      ];
    });
    await _expectError(transition, 'UNSUPPORTED_EDIT_TECHNIQUE',
        adj: {
          'adj-a': _adjCfg(),
          'adj-b': _adjCfg(),
        },
        frames: [20]);

    for (final muted in [false, true]) {
      final skipped = _editDoc(d, (j) {
        if (muted) {
          _track(j, 'vt-grand-2')['muted'] = true;
        } else {
          _clip(j, 'adj-grand')['enabled'] = false;
        }
      });
      expect(
        await _run(skipped,
            adj: {'adj-grand': {'adjustment': true, 'lift': 1.0, 'mask': 'hexagon'}},
            grades: {'nest-outer': _outerGrade}),
        orderedEquals(await _run(skipped, grades: {'nest-outer': _outerGrade})),
      );
    }
  });

  test('T12: coverageOverride validates length and replaces mask coverage', () {
    final rgba = _solid(8, 8, 80, 100, 120);
    final spec = ClipAdjustmentLayerSpec.fromProfessionalClipConfig(
      _adjCfg(mask: 'circle', lift: 1.0),
    );
    final plain = ClipAdjustmentLayerSpec.fromProfessionalClipConfig(
      _adjCfg(mask: null, lift: 1.0),
    );
    final ones = Float64List(64)..fillRange(0, 64, 1);
    final zeros = Float64List(64);
    final bad = Float64List(63);

    expect(
      () => applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: spec, localTimeSec: 0.3,
        coverageOverride: bad,
      ),
      throwsArgumentError,
    );
    expect(
      () => blendClipAdjustmentLayerRgba8(
        baseRgba: rgba, targetRgba: rgba, width: 8, height: 8, spec: spec,
        localTimeSec: 0.3, coverageOverride: bad,
      ),
      throwsArgumentError,
    );
    expect(
      applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: spec, localTimeSec: 0.3,
        coverageOverride: ones,
      ),
      orderedEquals(applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: plain, localTimeSec: 0.3,
      )),
    );
    expect(
      applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: spec, localTimeSec: 0.3,
        coverageOverride: zeros,
      ),
      orderedEquals(rgba),
    );
    expect(
      applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: spec, localTimeSec: 0.3,
      ),
      orderedEquals(applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: spec, localTimeSec: 0.3,
        coverageOverride: null,
      )),
    );

    final target = _solid(8, 8, 200, 30, 40);
    expect(
      blendClipAdjustmentLayerRgba8(
        baseRgba: rgba, targetRgba: target, width: 8, height: 8, spec: spec,
        localTimeSec: 0.3, coverageOverride: ones,
      ),
      orderedEquals(blendClipAdjustmentLayerRgba8(
        baseRgba: rgba, targetRgba: target, width: 8, height: 8, spec: plain,
        localTimeSec: 0.3,
      )),
    );
    expect(
      blendClipAdjustmentLayerRgba8(
        baseRgba: rgba, targetRgba: target, width: 8, height: 8, spec: spec,
        localTimeSec: 0.3, coverageOverride: zeros,
      ),
      orderedEquals(rgba),
    );
    final nan = Float64List(64)..[0] = double.nan;
    expect(
      () => applyClipAdjustmentLayerToRgba8(
        rgba: rgba, width: 8, height: 8, spec: spec, localTimeSec: 0.3,
        coverageOverride: nan,
      ),
      throwsArgumentError,
    );
  });
}
