import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart'
    show fitProgramRgbaIntoOutput;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;
import 'package:test/test.dart';

import '../support/fake_program_yuv420.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000201';
const _v2Id = '01950000-0000-7000-8000-000000000202';
const _v3Id = '01950000-0000-7000-8000-000000000203';
const _v4Id = '01950000-0000-7000-8000-000000000204';

const _swapRbCubeLut = '''
TITLE "SwapRB"
LUT_3D_SIZE 2
0.0 0.0 0.0
0.0 0.0 1.0
0.0 1.0 0.0
0.0 1.0 1.0
1.0 0.0 0.0
1.0 0.0 1.0
1.0 1.0 0.0
1.0 1.0 1.0
''';

const _badCubeLut = 'TITLE "Broken"\nLUT_3D_SIZE 2\n0.0 0.0 0.0\n';

const _leaf1Grade = <String, dynamic>{'saturation': 0.0};
const _leaf2Grade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
};
const _leaf3Grade = <String, dynamic>{'lift': -0.1, 'gain': 1.2};
const _outerGrade = <String, dynamic>{'lift': 0.15, 'gain': 0.8};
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

/// Top-left PiP box with given alpha; rest fully transparent.
Uint8List _pipBox(int w, int h, int r, int g, int b, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x < w ~/ 2 && y < h ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = alpha;
      }
    }
  }
  return out;
}

/// Bottom-right quarter box; rest fully transparent.
Uint8List _cornerBox(int w, int h, int r, int g, int b, {int alpha = 200}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x >= w ~/ 2 && y >= h ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = alpha;
      }
    }
  }
  return out;
}

/// Left half opaque, right half transparent.
Uint8List _leftHalf(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x < w ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = 255;
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Independent pixel oracle (plan §4.3).
// ---------------------------------------------------------------------------

Uint8List _gPrime(Uint8List rgba, Map<String, dynamic>? cfg) {
  if (cfg == null) return Uint8List.fromList(rgba);
  final spec = ClipColorGradeSpec.fromProfessionalClipConfig(cfg);
  if (spec.isIdentity) return Uint8List.fromList(rgba);
  final graded = applyClipColorGradeToRgba8(rgba, spec);
  final out = Uint8List.fromList(graded);
  for (var i = 3; i < rgba.length; i += 4) {
    if (rgba[i] == 0) {
      out[i - 3] = rgba[i - 3];
      out[i - 2] = rgba[i - 2];
      out[i - 1] = rgba[i - 1];
      out[i] = 0;
    }
  }
  return out;
}

List<int> _bg8(List<num> raw) {
  final b = [for (final c in raw) (c * 255.0).round().clamp(0, 255)];
  return b[3] == 0 ? [0, 0, 0, 0] : b;
}

int _q16(double v) => (v * 65536.0).round().clamp(0, 65536);

void _over(Uint8List dst, List<int> src) {
  for (var i = 0; i < dst.length; i += 4) {
    final sa = src[i + 3];
    if (sa == 0) continue;
    if (sa == 255 || dst[i + 3] == 0) {
      dst[i] = src[i];
      dst[i + 1] = src[i + 1];
      dst[i + 2] = src[i + 2];
      dst[i + 3] = sa;
      continue;
    }
    final s = sa / 255.0;
    final d = dst[i + 3] / 255.0;
    final ao = s + d * (1 - s);
    for (var c = 0; c < 3; c++) {
      dst[i + c] = ((src[i + c] * s + dst[i + c] * d * (1 - s)) / ao)
          .round()
          .clamp(0, 255);
    }
    dst[i + 3] = (ao * 255).round().clamp(0, 255);
  }
}

typedef _OracleLeaf = ({
  Uint8List rgba,
  int w,
  int h,
  Map<String, dynamic>? grade,
  double opacity,
});

Uint8List _referenceMultiLeafCompound({
  required int outW,
  required int outH,
  required List<num> innerBg,
  required List<_OracleLeaf> leaves,
  Map<String, dynamic>? outerGrade,
}) {
  final bg = _bg8(innerBg);
  final inner = _solid(outW, outH, bg[0], bg[1], bg[2], bg[3]);
  for (final leaf in leaves) {
    var y = _gPrime(leaf.rgba, leaf.grade);
    var lw = leaf.w;
    var lh = leaf.h;
    if (lw != outW || lh != outH) {
      final f = fitProgramRgbaIntoOutput(
        sourceWidth: lw,
        sourceHeight: lh,
        sourceRgba: y,
        outputWidth: outW,
        outputHeight: outH,
        padAlpha: 0,
      );
      y = Uint8List.fromList(f.rgba);
      for (var i = 3; i < y.length; i += 4) {
        if (y[i] == 0) {
          y[i - 3] = 0;
          y[i - 2] = 0;
          y[i - 1] = 0;
        }
      }
      lw = f.width;
      lh = f.height;
    }
    final oL = _q16(leaf.opacity);
    if (oL != 65536) {
      for (var i = 3; i < y.length; i += 4) {
        y[i] = ((y[i] * oL) + 32768) >> 16;
      }
    }
    _over(inner, y);
  }
  return _gPrime(inner, outerGrade);
}

Uint8List _rootStack(
  int w,
  int h,
  List<num> rootBg,
  List<({Uint8List rgba, int opacityQ16})> layers,
) => composeVideoTrackStackLinearLightReference(
  width: w,
  height: h,
  layers: [
    for (final l in layers)
      LinearTrackStackLayer(rgba: l.rgba, opacityQ16: l.opacityQ16),
  ],
  backgroundRgba8: _bg8(rootBg),
);

// ---------------------------------------------------------------------------
// Document fixtures
// ---------------------------------------------------------------------------

Map<String, dynamic> _range(Q start, Q dur) => {
  'start': start.toJson(),
  'duration': dur.toJson(),
};

Map<String, dynamic> _clipJson(
  String id,
  String trackId, {
  Q? start,
  required Q dur,
  Q? sourceStart,
  String sourceKind = 'asset',
  String? sourceId,
}) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': true,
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
  'sourceRange': _range(sourceStart ?? Q.of(0), dur),
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': _range(start ?? Q.of(0), dur),
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _videoTrackJson(
  String id,
  int order,
  String sequenceId,
  List<Map<String, dynamic>> items,
) => {
  'busId': null,
  'id': id,
  'items': items,
  'kind': 'video',
  'locked': false,
  'muted': false,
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

ProjectDocument _buildDoc({
  required List<Map<String, dynamic>> rootTracks,
  List<Map<String, dynamic>>? childTracks,
  List<Map<String, dynamic>> extraSequences = const [],
  List<Map<String, dynamic>> transitions = const [],
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 1],
  Q? duration,
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) {
  final dur = duration ?? Q.of(4);
  final json = <String, dynamic>{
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
        'packagePath':
            'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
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
    'projectId': 'gb1-pec-multileaf-compound-fixture',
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
    'rootSequenceId': 'sequence-main',
    'scenes': <dynamic>[],
    'schemaVersion': '2.0.0',
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'sequences': [
      _sequenceJson(
        id: 'sequence-main',
        background: rootBackground,
        duration: dur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        tracks: rootTracks,
        canvasW: canvasW,
        canvasH: canvasH,
      ),
      if (childTracks != null)
        _sequenceJson(
          id: 'seq-child',
          background: childBackground,
          duration: dur,
          fpsNum: fpsNum,
          fpsDen: fpsDen,
          tracks: childTracks,
          canvasW: canvasW,
          canvasH: canvasH,
        ),
      ...extraSequences,
    ],
    'shots': <dynamic>[],
    'title': 'GB1 PEC Multi-Leaf Compound Fixture',
    'transitions': transitions,
  };
  return ProjectDocument.fromJson(json);
}

ProjectDocument _multiLeafDoc({
  int leafCount = 2,
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 0],
  Q? duration,
  Q? outerStart,
  Q? outerSourceStart,
  Q? outerDur,
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
  List<Map<String, dynamic>> extraRootTracks = const [],
  List<Map<String, dynamic>> extraChildTracks = const [],
  List<Map<String, dynamic>> transitions = const [],
}) {
  final dur = duration ?? Q.of(4);
  final childTracks = <Map<String, dynamic>>[
    for (var i = 0; i < leafCount; i++)
      _videoTrackJson('vt-child-${i + 1}', i, 'seq-child', [
        _clipJson('leaf-v${i + 1}', 'vt-child-${i + 1}', dur: dur),
      ]),
    ...extraChildTracks,
  ];
  final oStart = outerStart ?? Q.of(0);
  final oDur = outerDur ?? dur;
  final oEnd = oStart + oDur;
  final rootItems = <Map<String, dynamic>>[
    if (oStart > Q.of(0)) _clipJson('pre-pad', _v1Id, start: Q.of(0), dur: oStart),
    _clipJson(
      'nest-1',
      _v1Id,
      start: oStart,
      sourceStart: outerSourceStart ?? Q.of(0),
      dur: oDur,
      sourceKind: 'sequence',
      sourceId: 'seq-child',
    ),
    if (oEnd < dur) _clipJson('post-pad', _v1Id, start: oEnd, dur: dur - oEnd),
  ];
  return _buildDoc(
    rootTracks: [
      _videoTrackJson(_v1Id, 0, 'sequence-main', rootItems),
      ...extraRootTracks,
    ],
    childTracks: childTracks,
    rootBackground: rootBackground,
    childBackground: childBackground,
    duration: dur,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    canvasW: canvasW,
    canvasH: canvasH,
    transitions: transitions,
  );
}

ProjectDocument _asMulti(ProjectDocument doc) {
  final json = doc.toJson();
  final dur = Q.fromJson(
    Map<String, dynamic>.from(json['sequences'][0]['duration'] as Map),
  );
  final tracks = json['sequences'][0]['tracks'] as List;
  final maxOrder = tracks
      .map((t) => ((t as Map)['order'] as num).toInt())
      .fold<int>(-1, (a, b) => a > b ? a : b);
  tracks.add(
    _videoTrackJson(_v4Id, maxOrder + 1, 'sequence-main', [
      _clipJson('plain-top', _v4Id, dur: dur),
    ]),
  );
  return _opacity(ProjectDocument.fromJson(json), 'plain-top', Q.of(0), 0.0);
}

ProjectDocument _opacity(
  ProjectDocument doc,
  String clipId,
  Q t,
  double v, {
  List<(Q, double)>? keys,
}) {
  final json = doc.toJson();
  final effects = json['effects'] as List;
  final fxId = 'fx-op-$clipId';
  effects.removeWhere((e) => (e as Map)['id'] == fxId);
  final all = keys ?? [(t, v)];
  effects.add({
    'enabled': true,
    'id': fxId,
    'keyframes': [
      for (var i = 0; i < all.length; i++)
        {
          'id': '$fxId-k$i',
          'param': 'value',
          'localTime': all[i].$1.toJson(),
          'value': all[i].$2,
          'interpolation': 'linear',
          'easing': null,
        },
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {'value': all.first.$2},
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': 'opacity',
    'version': '1',
  });
  for (final seq in json['sequences'] as List) {
    for (final tr in (seq as Map)['tracks'] as List) {
      for (final c in (tr as Map)['items'] as List) {
        if ((c as Map)['id'] == clipId) {
          final ids = (c['effectIds'] as List).cast<String>();
          if (!ids.contains(fxId)) c['effectIds'] = [...ids, fxId];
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
  double scaleX = 1,
  double scaleY = 1,
  List<(Q, double)> keyframes = const [],
}) {
  final json = doc.toJson();
  final fxId = 'fx-tf-$clipId';
  (json['effects'] as List).add({
    'enabled': true,
    'id': fxId,
    'keyframes': [
      for (var i = 0; i < keyframes.length; i++)
        {
          'id': '$fxId-k$i',
          'param': 'translateX',
          'localTime': keyframes[i].$1.toJson(),
          'value': keyframes[i].$2,
          'interpolation': 'linear',
          'easing': null,
        },
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {
      ...identityTransform2d,
      'translateX': translateX,
      'scaleX': scaleX,
      'scaleY': scaleY,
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

/// Multi-leaf aware test sampler. Records every isolated document passed to
/// [previewLayerDocumentAt] and resolves each single-leaf isolated child
/// sequence to its corresponding RGBA buffer.
class _MultiLeafSampler {
  _MultiLeafSampler(this.leafFrames);

  final Map<String, ({int w, int h, Uint8List rgba})> leafFrames;
  static const int fallbackW = 8;
  static const int fallbackH = 8;
  int previewCalls = 0;
  int layerCalls = 0;
  final sampledLayerDocs = <Map<String, dynamic>>[];
  final sampledLeafIds = <String>[];

  int get totalCalls => previewCalls + layerCalls;

  Map<String, dynamic>? _childSeq(Map<String, dynamic> docJson) {
    for (final s in (docJson['sequences'] as List)) {
      if ((s as Map)['id'] == 'seq-child') {
        return Map<String, dynamic>.from(s);
      }
    }
    return null;
  }

  SourcePreviewFrame _resolveLayerDoc(ProjectDocument d) {
    final json = d.toJson();
    final rootTracks = ((json['sequences'] as List).first as Map)['tracks'] as List;
    final samplingCompound = rootTracks.any(
      (t) => ((t as Map)['items'] as List).any((c) => (c as Map)['id'] == 'nest-1'),
    );
    if (!samplingCompound) {
      return _frame(fallbackW, fallbackH, _solid(fallbackW, fallbackH, 0, 0, 0, 0));
    }
    sampledLayerDocs.add(json);
    final child = _childSeq(json);
    if (child != null) {
      final tracks = (child['tracks'] as List).cast<Map>();
      if (tracks.length == 1) {
        final items = (tracks.single['items'] as List).cast<Map>();
        if (items.length == 1) {
          final id = items.single['id'] as String;
          sampledLeafIds.add(id);
          final spec = leafFrames[id];
          if (spec != null) {
            return _frame(spec.w, spec.h, Uint8List.fromList(spec.rgba));
          }
        }
      }
    }
    return _resolvePreviewDoc(d);
  }

  /// Normal previewDocumentAt simulation (used when no pathGrade + root adj).
  SourcePreviewFrame _resolvePreviewDoc(ProjectDocument d) {
    final json = d.toJson();
    final child = _childSeq(json);
    if (child != null) {
      final bg = _bg8((child['backgroundRGBA'] as List).cast<num>());
      final acc = _solid(fallbackW, fallbackH, bg[0], bg[1], bg[2], bg[3]);
      final tracks = (child['tracks'] as List).cast<Map>().toList()
        ..sort((a, b) => (a['order'] as num).compareTo(b['order'] as num));
      for (final tr in tracks) {
        for (final item in (tr['items'] as List).cast<Map>()) {
          final spec = leafFrames[item['id'] as String];
          if (spec != null) _over(acc, spec.rgba);
        }
      }
      return _frame(fallbackW, fallbackH, acc);
    }
    return _frame(fallbackW, fallbackH, _solid(fallbackW, fallbackH, 0, 0, 0, 0));
  }

  S1NativeCpuFrameSource source(
    ProjectDocument Function() doc, {
    bool withLayer = true,
  }) => S1NativeCpuFrameSource(
    liveDocument: doc,
    previewDocumentAt: (d, t) async {
      previewCalls++;
      return _resolvePreviewDoc(d);
    },
    previewLayerDocumentAt: withLayer
        ? (d, t) async {
            layerCalls++;
            return _resolveLayerDoc(d);
          }
        : null,
  );
}

Future<ProgramFramePixels> _render(
  S1NativeCpuFrameSource source,
  NormalizedTimelineSnapshot snap, {
  int frame = 3,
}) => source(
  ProgramCompositorInput(
    snapshot: snap,
    deliveryFrameIndex: frame,
    limiterChoice: const ProgramLimiterChoice(enabled: false),
  ),
);

final _nestReject = throwsA(
  isA<StudioException>()
      .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
      .having((e) => e.path, 'path', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED'),
);

final _transReject = throwsA(
  isA<StudioException>()
      .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
      .having((e) => e.path, 'path', 'NEST_TRANSITION_UNSUPPORTED'),
);

final _badLutReject = throwsA(
  isA<StudioException>().having(
    (e) => e.code,
    'code',
    'CLIP_COLOR_GRADE_LUT_INVALID',
  ),
);

void main() {
  final leaf1Rgba = _solid(8, 8, 220, 80, 40, 255);
  final leaf2Rgba = _pipBox(8, 8, 40, 180, 240, alpha: 200);
  final leaf3Rgba = _cornerBox(8, 8, 60, 220, 90, alpha: 180);
  final leafMap = <String, ({int w, int h, Uint8List rgba})>{
    'leaf-v1': (w: 8, h: 8, rgba: leaf1Rgba),
    'leaf-v2': (w: 8, h: 8, rgba: leaf2Rgba),
    'leaf-v3': (w: 8, h: 8, rgba: leaf3Rgba),
  };

  group('T1: 2-leaf and 3-leaf independent + outer grade & isolation', () {
    for (final bgCase in <(String, List<num>)>[
      ('transparent', [0, 0, 0, 0]),
      ('default opaque', [0, 0, 0, 1]),
      ('semi-transparent', [0.2, 0.6, 0.4, 0.5]),
    ]) {
      for (final multi in [false, true]) {
        final mode = multi ? 'multi-track' : 'single-track';
        test(
          'T1: 2-leaf independent + outer grade (${bgCase.$1}, $mode)',
          () async {
            final baseDoc = _multiLeafDoc(
              leafCount: 2,
              childBackground: bgCase.$2,
            );
            final doc = multi ? _asMulti(baseDoc) : baseDoc;
            final beforeJson = jsonEncode(doc.toJson());
            final sampler = _MultiLeafSampler(leafMap);
            final snap = _snapshot(
              grades: {
                'leaf-v1': _leaf1Grade,
                'leaf-v2': _leaf2Grade,
                'nest-1': _outerGrade,
              },
            );
            final out = await _render(sampler.source(() => doc), snap);

            final expectedInner = _referenceMultiLeafCompound(
              outW: 8,
              outH: 8,
              innerBg: bgCase.$2,
              leaves: [
                (rgba: leaf1Rgba, w: 8, h: 8, grade: _leaf1Grade, opacity: 1.0),
                (rgba: leaf2Rgba, w: 8, h: 8, grade: _leaf2Grade, opacity: 1.0),
              ],
              outerGrade: _outerGrade,
            );
            final expected = _rootStack(
              8,
              8,
              const [0, 0, 0, 1],
              [(rgba: expectedInner, opacityQ16: 65536)],
            );
            expect(out.rgba, orderedEquals(expected));

            // Anti-order: dropping leaf-v2 grade must produce a different image.
            final missingLeaf2Grade = _referenceMultiLeafCompound(
              outW: 8,
              outH: 8,
              innerBg: bgCase.$2,
              leaves: [
                (rgba: leaf1Rgba, w: 8, h: 8, grade: _leaf1Grade, opacity: 1.0),
                (rgba: leaf2Rgba, w: 8, h: 8, grade: null, opacity: 1.0),
              ],
              outerGrade: _outerGrade,
            );
            expect(
              out.rgba,
              isNot(
                orderedEquals(
                  _rootStack(8, 8, const [0, 0, 0, 1], [
                    (rgba: missingLeaf2Grade, opacityQ16: 65536),
                  ]),
                ),
              ),
            );

            // Isolation check: strictly 2 isolated single-leaf samples in
            // bottom-to-top order with transparent child background.
            expect(sampler.sampledLeafIds, orderedEquals(['leaf-v1', 'leaf-v2']));
            for (final sampled in sampler.sampledLayerDocs) {
              final child = (sampled['sequences'] as List)
                  .cast<Map>()
                  .firstWhere((s) => s['id'] == 'seq-child');
              expect(child['backgroundRGBA'], equals([0, 0, 0, 0]));
              final tracks = child['tracks'] as List;
              expect(tracks.length, 1);
              expect(((tracks.single as Map)['items'] as List).length, 1);
            }
            expect(jsonEncode(doc.toJson()), beforeJson);
          },
        );
      }
    }

    test('T1: 3-leaf independent + outer grade (single + multi track)', () async {
      final baseDoc = _multiLeafDoc(
        leafCount: 3,
        childBackground: const [0.1, 0.2, 0.3, 0.5],
      );
      final snap = _snapshot(
        grades: {
          'leaf-v1': _leaf1Grade,
          'leaf-v2': _leaf2Grade,
          'leaf-v3': _leaf3Grade,
          'nest-1': _outerGrade,
        },
      );
      final expectedInner = _referenceMultiLeafCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0.1, 0.2, 0.3, 0.5],
        leaves: [
          (rgba: leaf1Rgba, w: 8, h: 8, grade: _leaf1Grade, opacity: 1.0),
          (rgba: leaf2Rgba, w: 8, h: 8, grade: _leaf2Grade, opacity: 1.0),
          (rgba: leaf3Rgba, w: 8, h: 8, grade: _leaf3Grade, opacity: 1.0),
        ],
        outerGrade: _outerGrade,
      );
      final expected = _rootStack(
        8,
        8,
        const [0, 0, 0, 1],
        [(rgba: expectedInner, opacityQ16: 65536)],
      );

      for (final multi in [false, true]) {
        final doc = multi ? _asMulti(baseDoc) : baseDoc;
        final sampler = _MultiLeafSampler(leafMap);
        final out = await _render(sampler.source(() => doc), snap);
        expect(out.rgba, orderedEquals(expected));
        expect(
          sampler.sampledLeafIds,
          orderedEquals(['leaf-v1', 'leaf-v2', 'leaf-v3']),
        );
      }
    });
  });

  group('T2: per-leaf opacity, offscreen group opacity & rational time', () {
    test(
      'T2: offscreen group opacity avoids inner bleed-through (single + multi)',
      () async {
        final opaquePip = _pipBox(8, 8, 20, 220, 240, alpha: 255);
        final opaqueMap = <String, ({int w, int h, Uint8List rgba})>{
          'leaf-v1': (w: 8, h: 8, rgba: leaf1Rgba),
          'leaf-v2': (w: 8, h: 8, rgba: opaquePip),
        };
        var baseDoc = _multiLeafDoc(
          leafCount: 2,
          childBackground: const [0, 0, 0, 0],
        );
        baseDoc = _opacity(baseDoc, 'leaf-v1', Q.of(0), 0.8);
        baseDoc = _opacity(baseDoc, 'leaf-v2', Q.of(0), 1.0);
        baseDoc = _opacity(baseDoc, 'nest-1', Q.of(0), 0.5);

        final snap = _snapshot(
          grades: {'leaf-v1': _leaf1Grade, 'nest-1': _outerGrade},
        );
        final expectedInner = _referenceMultiLeafCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 0],
          leaves: [
            (rgba: leaf1Rgba, w: 8, h: 8, grade: _leaf1Grade, opacity: 0.8),
            (rgba: opaquePip, w: 8, h: 8, grade: null, opacity: 1.0),
          ],
          outerGrade: _outerGrade,
        );
        final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [(rgba: expectedInner, opacityQ16: _q16(0.5))],
        );

        // Naive per-leaf outer opacity multiplication leaks leaf-v1 through leaf-v2.
        final wrongNaiveInner = _referenceMultiLeafCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 0],
          leaves: [
            (rgba: leaf1Rgba, w: 8, h: 8, grade: _leaf1Grade, opacity: 0.4),
            (rgba: opaquePip, w: 8, h: 8, grade: null, opacity: 0.5),
          ],
          outerGrade: _outerGrade,
        );
        final wrongNaive = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [(rgba: wrongNaiveInner, opacityQ16: 65536)],
        );
        expect(expected, isNot(orderedEquals(wrongNaive)));

        for (final multi in [false, true]) {
          final doc = multi ? _asMulti(baseDoc) : baseDoc;
          final sampler = _MultiLeafSampler(opaqueMap);
          final out = await _render(sampler.source(() => doc), snap);
          expect(out.rgba, orderedEquals(expected));
        }
      },
    );

    test(
      'T2: 24 fps & 29.97 fps non-zero timelineRange/sourceRange keyframe alignment',
      () async {
        for (final rate in [(24, 1), (30000, 1001)]) {
          Q fTime(int frames) =>
              Q(BigInt.from(frames * rate.$2), BigInt.from(rate.$1));
          final startQ = fTime(30);
          final srcStartQ = fTime(30);
          final outerDurQ = fTime(120);
          final totalDurQ = fTime(240);
          final keyEndQ = fTime(120);
          var doc = _multiLeafDoc(
            leafCount: 2,
            childBackground: const [0, 0, 0, 0],
            duration: totalDurQ,
            outerStart: startQ,
            outerSourceStart: srcStartQ,
            outerDur: outerDurQ,
            fpsNum: rate.$1,
            fpsDen: rate.$2,
          );
          doc = _opacity(
            doc,
            'leaf-v1',
            Q.of(0),
            0.2,
            keys: [(Q.of(0), 0.2), (keyEndQ, 1.0)],
          );
          doc = _opacity(doc, 'leaf-v2', Q.of(0), 0.5);
          doc = _opacity(
            doc,
            'nest-1',
            Q.of(0),
            1.0,
            keys: [(Q.of(0), 1.0), (keyEndQ, 0.2)],
          );

          final fps = FrameRate(rate.$1, rate.$2);
          final frameIdx = 60;
          final t = fps.quantize(fTime(frameIdx), Rounding.floor);
          final l0 = t - startQ;
          final l1 = srcStartQ + l0;
          final keyEndSec = keyEndQ.n.toDouble() / keyEndQ.d.toDouble();
          final v1Op = (0.2 +
                  0.8 * ((l1.n.toDouble() / l1.d.toDouble()) / keyEndSec))
              .clamp(0.0, 1.0);
          final outOp = (1.0 -
                  0.8 * ((l0.n.toDouble() / l0.d.toDouble()) / keyEndSec))
              .clamp(0.0, 1.0);

          final snap = _snapshot(grades: {'leaf-v2': _leaf2Grade});
          final expectedInner = _referenceMultiLeafCompound(
            outW: 8,
            outH: 8,
            innerBg: const [0, 0, 0, 0],
            leaves: [
              (rgba: leaf1Rgba, w: 8, h: 8, grade: null, opacity: v1Op),
              (rgba: leaf2Rgba, w: 8, h: 8, grade: _leaf2Grade, opacity: 0.5),
            ],
          );
          final expected = _rootStack(
            8,
            8,
            const [0, 0, 0, 1],
            [(rgba: expectedInner, opacityQ16: _q16(outOp))],
          );

          final sampler = _MultiLeafSampler(leafMap);
          final out = await _render(
            sampler.source(() => doc),
            snap,
            frame: frameIdx,
          );
          expect(out.rgba, orderedEquals(expected));
        }
      },
    );
  });

  group('T3: inner leaf transform2d, size mismatch padding & outer offscreen transform', () {
    test(
      'T3: inner leaf transform2d + smaller source padAlpha=0 + LUT alpha=0 protection',
      () async {
        final smallLeaf2 = _leftHalf(4, 4, 240, 60, 20);
        final mixedMap = <String, ({int w, int h, Uint8List rgba})>{
          'leaf-v1': (w: 8, h: 8, rgba: leaf1Rgba),
          'leaf-v2': (w: 4, h: 4, rgba: smallLeaf2),
        };
        var doc = _multiLeafDoc(
          leafCount: 2,
          childBackground: const [0, 0, 0, 0],
        );
        doc = _transform(doc, 'leaf-v2', translateX: 2.0, scaleX: 0.5, scaleY: 0.5);

        final snap = _snapshot(
          grades: {'leaf-v2': _leaf2Grade, 'nest-1': _outerGrade},
        );
        final expectedInner = _referenceMultiLeafCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 0],
          leaves: [
            (rgba: leaf1Rgba, w: 8, h: 8, grade: null, opacity: 1.0),
            (rgba: smallLeaf2, w: 4, h: 4, grade: _leaf2Grade, opacity: 1.0),
          ],
          outerGrade: _outerGrade,
        );
        final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [(rgba: expectedInner, opacityQ16: 65536)],
        );

        for (final multi in [false, true]) {
          final d = multi ? _asMulti(doc) : doc;
          final sampler = _MultiLeafSampler(mixedMap);
          final out = await _render(sampler.source(() => d), snap);
          expect(out.rgba, orderedEquals(expected));
        }
      },
    );

    Uint8List refTranslateX(Uint8List rgba, int w, int h, double tx) {
      final out = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          var u = x - tx;
          final ru = u.roundToDouble();
          if ((u - ru).abs() < 1e-9) u = ru;
          final ix = u.floor();
          final fx = u - ix;
          final dstOff = (y * w + x) * 4;
          if (fx == 0.0) {
            if (ix >= 0 && ix < w) {
              final srcOff = (y * w + ix) * 4;
              if (rgba[srcOff + 3] != 0) {
                out[dstOff] = rgba[srcOff];
                out[dstOff + 1] = rgba[srcOff + 1];
                out[dstOff + 2] = rgba[srcOff + 2];
                out[dstOff + 3] = rgba[srcOff + 3];
              }
            }
            continue;
          }
          var alphaAcc = 0.0;
          var rAcc = 0.0;
          var gAcc = 0.0;
          var bAcc = 0.0;
          for (final (sxp, wx) in [(ix, 1.0 - fx), (ix + 1, fx)]) {
            if (wx == 0.0 || sxp < 0 || sxp >= w) continue;
            final srcOff = (y * w + sxp) * 4;
            final srcA = rgba[srcOff + 3];
            if (srcA == 0) continue;
            final wt = wx * srcA / 255.0;
            alphaAcc += wt;
            rAcc += decodeBt709(rgba[srcOff]) * wt;
            gAcc += decodeBt709(rgba[srcOff + 1]) * wt;
            bAcc += decodeBt709(rgba[srcOff + 2]) * wt;
          }
          final outA = (alphaAcc * 255.0).round().clamp(0, 255);
          if (outA == 0) continue;
          out[dstOff] = encodeBt709(rAcc / alphaAcc);
          out[dstOff + 1] = encodeBt709(gAcc / alphaAcc);
          out[dstOff + 2] = encodeBt709(bAcc / alphaAcc);
          out[dstOff + 3] = outA;
        }
      }
      return out;
    }

    test(
      'T3: outer non-identity and identity-keyframed transform2d rendered offscreen',
      () async {
        final snap = _snapshot(grades: {'nest-1': _outerGrade});
        final baseInner = _referenceMultiLeafCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 1],
          leaves: [
            (rgba: leaf1Rgba, w: 8, h: 8, grade: null, opacity: 1.0),
            (rgba: leaf2Rgba, w: 8, h: 8, grade: null, opacity: 1.0),
          ],
          outerGrade: _outerGrade,
        );
        final shiftedInner = refTranslateX(baseInner, 8, 8, 1.5);
        final expectedShifted = _rootStack(8, 8, const [0, 0, 0, 1], [
          (rgba: shiftedInner, opacityQ16: 65536),
        ]);
        for (final multi in [false, true]) {
          final baseDoc = multi
              ? _asMulti(_multiLeafDoc(leafCount: 2))
              : _multiLeafDoc(leafCount: 2);
          final noTfOut = await _render(
            _MultiLeafSampler(leafMap).source(() => baseDoc),
            snap,
          );
          final shiftedDoc = _transform(baseDoc, 'nest-1', translateX: 1.5);
          final shiftedOut = await _render(
            _MultiLeafSampler(leafMap).source(() => shiftedDoc),
            snap,
          );
          expect(shiftedOut.rgba, orderedEquals(expectedShifted));

          final idKfDoc = _transform(
            baseDoc,
            'nest-1',
            keyframes: [(Q.of(0), 0.0), (Q.of(2), 0.0)],
          );
          final idKfOut = await _render(
            _MultiLeafSampler(leafMap).source(() => idKfDoc),
            snap,
          );
          expect(idKfOut.rgba, orderedEquals(noTfOut.rgba));
        }
      },
    );
  });

  group('T4: root upper-track adjustment layers over multi-leaf compound', () {
    const adj1 = <String, dynamic>{
      'adjustment': true,
      'enabled': true,
      'lift': 0.1,
      'gain': 0.9,
      'opacity': 1.0,
    };
    const adj2 = <String, dynamic>{
      'adjustment': true,
      'enabled': true,
      'saturation': 0.0,
      'opacity': 0.5,
    };

    test('T4: root adjustment only (no path grade) succeeds 0-LSB', () async {
      final doc = _multiLeafDoc(
        leafCount: 2,
        childBackground: const [0, 0, 0, 1],
        extraRootTracks: [
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('adj-root-1', _v2Id, dur: Q.of(4)),
          ]),
        ],
      );
      final snap = _snapshot(adjustments: {'adj-root-1': adj1});
      final sampler = _MultiLeafSampler(leafMap);
      final out = await _render(sampler.source(() => doc), snap);

      final inner = _referenceMultiLeafCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0, 0, 0, 1],
        leaves: [
          (rgba: leaf1Rgba, w: 8, h: 8, grade: null, opacity: 1.0),
          (rgba: leaf2Rgba, w: 8, h: 8, grade: null, opacity: 1.0),
        ],
      );
      final plainDoc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('plain-base', _v1Id, dur: Q.of(4)),
          ]),
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('adj-root-1', _v2Id, dur: Q.of(4)),
          ]),
        ],
      );
      final refSource = S1NativeCpuFrameSource(
        liveDocument: () => plainDoc,
        previewDocumentAt: (d, t) async => _frame(8, 8, Uint8List.fromList(inner)),
        previewLayerDocumentAt: (d, t) async => _frame(8, 8, Uint8List.fromList(inner)),
      );
      final refOut = await _render(refSource, snap);
      expect(out.rgba, orderedEquals(refOut.rgba));
    });

    test(
      'T4: multi-leaf path grades + 2 stacked root adjustment layers (with strength)',
      () async {
        final doc = _multiLeafDoc(
          leafCount: 2,
          childBackground: const [0.1, 0.2, 0.3, 1],
          extraRootTracks: [
            _videoTrackJson(_v2Id, 1, 'sequence-main', [
              _clipJson('adj-root-1', _v2Id, dur: Q.of(4)),
            ]),
            _videoTrackJson(_v3Id, 2, 'sequence-main', [
              _clipJson('adj-root-2', _v3Id, dur: Q.of(4)),
            ]),
          ],
        );
        final snap = _snapshot(
          grades: {
            'leaf-v1': _leaf1Grade,
            'leaf-v2': _leaf2Grade,
            'nest-1': _outerGrade,
          },
          adjustments: {'adj-root-1': adj1, 'adj-root-2': adj2},
        );
        final sampler = _MultiLeafSampler(leafMap);
        final out = await _render(sampler.source(() => doc), snap);

        final inner = _referenceMultiLeafCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0.1, 0.2, 0.3, 1],
          leaves: [
            (rgba: leaf1Rgba, w: 8, h: 8, grade: _leaf1Grade, opacity: 1.0),
            (rgba: leaf2Rgba, w: 8, h: 8, grade: _leaf2Grade, opacity: 1.0),
          ],
          outerGrade: _outerGrade,
        );
        final plainDoc = _buildDoc(
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('plain-base', _v1Id, dur: Q.of(4)),
            ]),
            _videoTrackJson(_v2Id, 1, 'sequence-main', [
              _clipJson('adj-root-1', _v2Id, dur: Q.of(4)),
            ]),
            _videoTrackJson(_v3Id, 2, 'sequence-main', [
              _clipJson('adj-root-2', _v3Id, dur: Q.of(4)),
            ]),
          ],
        );
        final refSource = S1NativeCpuFrameSource(
          liveDocument: () => plainDoc,
          previewDocumentAt: (d, t) async => _frame(8, 8, Uint8List.fromList(inner)),
          previewLayerDocumentAt: (d, t) async => _frame(8, 8, Uint8List.fromList(inner)),
        );
        final refOut = await _render(
          refSource,
          _snapshot(adjustments: {'adj-root-1': adj1, 'adj-root-2': adj2}),
        );
        expect(out.rgba, orderedEquals(refOut.rgba));
      },
    );
  });

  group('T5: Fail-Closed pre-sampling guards (0 samples)', () {
    test('T5: recursive 3-level nest renders 0-LSB; depth 9 rejected with 0 samples', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson(
              'nest-1',
              _v1Id,
              dur: Q.of(4),
              sourceKind: 'sequence',
              sourceId: 'seq-child',
            ),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child-1', 0, 'seq-child', [
            _clipJson(
              'nest-inner',
              'vt-child-1',
              dur: Q.of(4),
              sourceKind: 'sequence',
              sourceId: 'seq-grand',
            ),
          ]),
          _videoTrackJson('vt-child-2', 1, 'seq-child', [
            _clipJson('leaf-v2', 'vt-child-2', dur: Q.of(4)),
          ]),
        ],
        extraSequences: [
          _sequenceJson(
            id: 'seq-grand',
            background: const [0, 0, 0, 0],
            duration: Q.of(4),
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-grand', 0, 'seq-grand', [
                _clipJson('leaf-grand', 'vt-grand', dur: Q.of(4)),
              ]),
            ],
          ),
        ],
      );
      Map<String, dynamic> depthNine() {
        final j = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
        final seqs = j['sequences'] as List;
        final grand = seqs.cast<Map>().singleWhere((s) => s['id'] == 'seq-grand');
        final grandTrack = (grand['tracks'] as List).first as Map;
        final originalLeaf = Map<String, dynamic>.from((grandTrack['items'] as List).first as Map);
        var track = grandTrack;
        for (var d = 4; d <= 9; d++) {
          final seqId = 'seq-deep-$d';
          final trackId = 'vt-deep-$d';
          track['items'] = [
            <String, dynamic>{
              ...originalLeaf,
              'id': 'nest-deep-$d',
              'trackId': track['id'],
              'source': <String, dynamic>{
                'id': seqId,
                'kind': 'sequence',
                'streamId': null,
                'version': '1',
              },
            },
          ];
          final nextTrack = <String, dynamic>{
            ...Map<String, dynamic>.from(grandTrack),
            'id': trackId,
            'sequenceId': seqId,
            'items': [
              <String, dynamic>{...originalLeaf, 'trackId': trackId},
            ],
          };
          seqs.add(<String, dynamic>{
            ...Map<String, dynamic>.from(grand),
            'id': seqId,
            'name': seqId,
            'tracks': [nextTrack],
          });
          track = nextTrack;
        }
        return j;
      }

      final grades = <String, Map<String, dynamic>>{
        'leaf-grand': _leaf1Grade,
        'nest-inner': {'saturation': 1.25},
        'leaf-v2': _leaf3Grade,
        'nest-1': _outerGrade,
      };
      final inner = _gPrime(_gPrime(leaf1Rgba, _leaf1Grade), {'saturation': 1.25});
      _over(inner, _gPrime(leaf2Rgba, _leaf3Grade));
      final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
        (rgba: _gPrime(inner, _outerGrade), opacityQ16: 65536),
      ]);
      final before = jsonEncode(doc.toJson());
      for (final multi in [false, true]) {
        final d = multi ? _asMulti(doc) : doc;
        var previewCalls = 0;
        var layerCalls = 0;
        final sampled = <String>[];
        final source = S1NativeCpuFrameSource(
          liveDocument: () => d,
          previewDocumentAt: (_, _) async {
            previewCalls++;
            return _frame(8, 8, _solid(8, 8, 0, 0, 0, 0));
          },
          previewLayerDocumentAt: (sample, _) async {
            layerCalls++;
            final j = sample.toJson();
            final seqs = (j['sequences'] as List).cast<Map>();
            var seqId = 'seq-child';
            for (var depth = 0; depth < 9; depth++) {
              final seq = seqs.singleWhere((s) => s['id'] == seqId);
              final tracks = (seq['tracks'] as List).cast<Map>();
              expect(tracks, hasLength(1));
              expect(seq['backgroundRGBA'], [0, 0, 0, 0]);
              final clip = (tracks.single['items'] as List).single as Map;
              final srcRef = clip['source'] as Map;
              if (srcRef['kind'] == 'sequence') {
                seqId = srcRef['id'] as String;
                continue;
              }
              final id = clip['id'] as String;
              sampled.add(id);
              if (id == 'leaf-grand') {
                return _frame(8, 8, Uint8List.fromList(leaf1Rgba));
              }
              if (id == 'leaf-v2') {
                return _frame(8, 8, Uint8List.fromList(leaf2Rgba));
              }
              break;
            }
            throw StateError('Unexpected isolated sample');
          },
        );
        // The multi-track fixture has a zero-opacity upper plain track.
        final multiOrSingle = multi
            ? S1NativeCpuFrameSource(
                liveDocument: () => d,
                previewDocumentAt: (_, _) async {
                  previewCalls++;
                  return _frame(8, 8, _solid(8, 8, 0, 0, 0, 0));
                },
                previewLayerDocumentAt: (sample, t) async {
                  final j = sample.toJson();
                  final root = (j['sequences'] as List).cast<Map>().singleWhere(
                    (s) => s['id'] == j['rootSequenceId'],
                  );
                  final isPlain = (root['tracks'] as List).cast<Map>().every(
                    (tr) => (tr['items'] as List).cast<Map>().any((c) => c['id'] == 'plain-top'),
                  );
                  if (isPlain) {
                    layerCalls++;
                    return _frame(8, 8, _solid(8, 8, 0, 0, 0, 0));
                  }
                  return source.previewLayerDocumentAt!(sample, t);
                },
              )
            : source;
        final preview = await _render(multiOrSingle, _snapshot(grades: grades));
        expect(preview.rgba, orderedEquals(expected), reason: 'multi=$multi');
        expect(previewCalls, 0);
        expect(sampled, orderedEquals(['leaf-grand', 'leaf-v2']));
        sampled.clear();
        final exported = await _render(
          multiOrSingle,
          _snapshot(grades: grades, fixedProjectJson: d.toJson()),
        );
        expect(exported.width, preview.width);
        expect(exported.height, preview.height);
        expect(exported.rgba, orderedEquals(expected));
        expect(sampled, orderedEquals(['leaf-grand', 'leaf-v2']));

        final deep = depthNine();
        deep['sequences'][0] = jsonDecode(jsonEncode(d.toJson()['sequences'][0]));
        previewCalls = 0;
        layerCalls = 0;
        await expectLater(
          _render(multiOrSingle, _snapshot(grades: grades, fixedProjectJson: deep)),
          throwsA(isA<StudioException>().having((e) => e.code, 'code', 'NEST_DEPTH')),
        );
        expect(previewCalls + layerCalls, 0);

        final maskedPreview = await _render(
          multiOrSingle,
          _snapshot(
            grades: grades,
            masks: {'leaf-grand': {'mask': 'circle'}},
          ),
        );
        expect(maskedPreview.rgba, isNot(orderedEquals(preview.rgba)));
      }
      expect(jsonEncode(doc.toJson()), before);
    });

    test('T5: masked inner adjustment layer renders (PEC 2-c3-b2)', () async {
      final doc = _multiLeafDoc(
        leafCount: 2,
        extraChildTracks: [
          _videoTrackJson('vt-child-adj', 2, 'seq-child', [
            _clipJson('inner-adj', 'vt-child-adj', dur: Q.of(4)),
          ]),
        ],
      );
      final masked = await _render(
        _MultiLeafSampler(leafMap).source(() => doc),
        _snapshot(
          grades: {'nest-1': _outerGrade},
          adjustments: {
            'inner-adj': {
              'adjustment': true,
              'enabled': true,
              'lift': 0.2,
              'mask': 'circle',
            },
          },
        ),
      );
      final full = await _render(
        _MultiLeafSampler(leafMap).source(() => doc),
        _snapshot(
          grades: {'nest-1': _outerGrade},
          adjustments: {'inner-adj': {'adjustment': true, 'lift': 0.2}},
        ),
      );
      expect(masked.rgba, isNot(orderedEquals(full.rgba)));
    });

    test('T5: invalid LUT on zero-opacity active leaf rejected with 0 samples', () async {
      var doc = _multiLeafDoc(leafCount: 2);
      doc = _opacity(doc, 'leaf-v2', Q.of(0), 0.0);
      final sampler = _MultiLeafSampler(leafMap);
      await expectLater(
        _render(
          sampler.source(() => doc),
          _snapshot(grades: {'leaf-v2': _badLutGrade}),
        ),
        _badLutReject,
      );
      expect(sampler.totalCalls, 0);
    });

    test('T5: mask on active leaf renders (PEC 2-c3-b1); retime still rejected with 0 samples', () async {
      final doc = _multiLeafDoc(leafCount: 2);
      final unmasked = await _render(
        _MultiLeafSampler(leafMap).source(() => doc),
        _snapshot(grades: {'nest-1': _outerGrade}),
      );
      final masked = await _render(
        _MultiLeafSampler(leafMap).source(() => doc),
        _snapshot(
          grades: {'nest-1': _outerGrade},
          masks: {'leaf-v2': {'mask': 'circle'}},
        ),
      );
      expect(masked.rgba, isNot(orderedEquals(unmasked.rgba)));

      final retimeSampler = _MultiLeafSampler(leafMap);
      await expectLater(
        _render(
          retimeSampler.source(() => doc),
          _snapshot(
            grades: {'nest-1': _outerGrade},
            retimes: {'leaf-v2': {'pecReverse': true}},
          ),
        ),
        _nestReject,
      );
      expect(retimeSampler.totalCalls, 0);
    });

    test('T5: root adjustment transition above multi-leaf rejected with 0 samples', () async {
      final doc = _multiLeafDoc(
        leafCount: 2,
        extraRootTracks: [
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('adj-a', _v2Id, start: Q.of(0), dur: Q.of(2)),
            _clipJson('adj-b', _v2Id, start: Q.of(2), sourceStart: Q.of(2), dur: Q.of(2)),
          ]),
        ],
        transitions: [
          {
            'id': 'tr-adj',
            'version': '1',
            'sequenceId': 'sequence-main',
            'trackId': _v2Id,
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
        ],
      );
      final sampler = _MultiLeafSampler(leafMap);
      await expectLater(
        _render(
          sampler.source(() => doc),
          _snapshot(
            grades: {'leaf-v1': _leaf1Grade},
            adjustments: {
              'adj-a': {'adjustment': true, 'enabled': true, 'lift': 0.2},
              'adj-b': {'adjustment': true, 'enabled': true, 'lift': 0.2},
            },
          ),
          frame: 20,
        ),
        _transReject,
      );
      expect(sampler.totalCalls, 0);
    });

    test(
      'T5: invalid multi-leaf compound on second track prevents sampling first track',
      () async {
        final base = _transform(
          _multiLeafDoc(leafCount: 2),
          'nest-1',
          translateX: 3.0,
        );
        final json = base.toJson();
        final tracks = json['sequences'][0]['tracks'] as List;
        final compoundTrack = tracks.removeAt(0) as Map;
        tracks.add(
          _videoTrackJson(_v2Id, 0, 'sequence-main', [
            _clipJson('plain-bottom', _v2Id, dur: Q.of(4)),
          ]),
        );
        compoundTrack['order'] = 1;
        tracks.add(compoundTrack);
        final doc = ProjectDocument.fromJson(json);
        final sampler = _MultiLeafSampler(leafMap);
        await expectLater(
          _render(
            sampler.source(() => doc),
            _snapshot(
              grades: {'nest-1': _outerGrade},
              retimes: {
                'leaf-v2': {'pecReverse': true},
              },
            ),
          ),
          _nestReject,
        );
        expect(sampler.totalCalls, 0);
      },
    );
  });

  group('T6: preview vs offline export 0-LSB RGBA byte-for-byte parity', () {
    for (final bgCase in <(String, List<num>)>[
      ('transparent', [0, 0, 0, 0]),
      ('default opaque', [0, 0, 0, 1]),
      ('semi-transparent', [0.2, 0.7, 0.4, 0.5]),
    ]) {
      test(
        'T6: preview == fixedProjectJson export (${bgCase.$1} + offscreen opacity + root adj)',
        () async {
          var doc = _multiLeafDoc(
            leafCount: 2,
            childBackground: bgCase.$2,
            extraRootTracks: [
              _videoTrackJson(_v2Id, 1, 'sequence-main', [
                _clipJson('adj-top', _v2Id, dur: Q.of(4)),
              ]),
            ],
          );
          doc = _opacity(doc, 'leaf-v1', Q.of(0), 0.75);
          doc = _opacity(doc, 'leaf-v2', Q.of(0), 0.6);
          doc = _opacity(doc, 'nest-1', Q.of(0), 0.5);

          final grades = {
            'leaf-v1': _leaf1Grade,
            'leaf-v2': _leaf2Grade,
            'nest-1': _outerGrade,
          };
          final adjustments = {
            'adj-top': {
              'adjustment': true,
              'enabled': true,
              'lift': 0.08,
              'gain': 0.92,
              'opacity': 1.0,
            },
          };

          final previewSampler = _MultiLeafSampler(leafMap);
          final previewComp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            rgbaToYuv420: fakeProgramRgbaToYuv420,
            nativeFrameSource: previewSampler.source(() => doc).call,
          );
          final preview = await previewComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(grades: grades, adjustments: adjustments),
              deliveryFrameIndex: 3,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );

          final unrelatedDoc = _multiLeafDoc(leafCount: 2);
          final exportSampler = _MultiLeafSampler(leafMap);
          final exportComp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            rgbaToYuv420: fakeProgramRgbaToYuv420,
            nativeFrameSource: exportSampler.source(() => unrelatedDoc).call,
          );
          final exported = await exportComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                grades: grades,
                adjustments: adjustments,
                fixedProjectJson: doc.toJson(),
              ),
              deliveryFrameIndex: 3,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );

          expect(exported.width, preview.width);
          expect(exported.height, preview.height);
          expect(exported.rgba, orderedEquals(preview.rgba));
        },
      );
    }
  });
}
