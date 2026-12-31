import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        ClipAdjustmentLayerSpec,
        applyClipAdjustmentLayerToRgba8,
        blendClipAdjustmentLayerRgba8;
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
const _v1Id = '01950000-0000-7000-8000-000000000301';
const _v2Id = '01950000-0000-7000-8000-000000000302';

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
const _outerGrade = <String, dynamic>{'lift': 0.12, 'gain': 0.85};
const _adjLutGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
  'lift': 0.25,
};
const _adjWheelsGrade = <String, dynamic>{
  'lift': -0.05,
  'gain': 1.15,
  'saturation': 1.25,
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
// Independent pixel oracle (PEC 2-b plan §4.4)
// ---------------------------------------------------------------------------

List<int> _bg8(List<num> raw) {
  final b = [for (final c in raw) (c * 255.0).round().clamp(0, 255)];
  return b[3] == 0 ? [0, 0, 0, 0] : b;
}

int _q16(double v) => (v * 65536.0).round().clamp(0, 65536);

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

Uint8List _oracleApplyAdj({
  required Uint8List below,
  required int width,
  required int height,
  required Map<String, dynamic> adjCfg,
  Map<String, dynamic>? gradeCfg,
  double localTimeSec = 0.0,
  double layerOpacity = 1.0,
  bool preserveZeroAlpha = true,
}) {
  final spec = ClipAdjustmentLayerSpec.fromProfessionalClipConfig(adjCfg);
  var current = Uint8List.fromList(below);
  if (gradeCfg != null && gradeCfg.isNotEmpty) {
    final effectiveMap =
        spec.enabled && spec.exposureStops.abs() > 1e-9 && gradeCfg.containsKey('lift')
        ? (Map<String, dynamic>.from(gradeCfg)..remove('lift'))
        : gradeCfg;
    final gradeSpec = ClipColorGradeSpec.fromProfessionalClipConfig(effectiveMap);
    if (!gradeSpec.isIdentity) {
      final graded = applyClipColorGradeToRgba8(below, gradeSpec);
      current = blendClipAdjustmentLayerRgba8(
        baseRgba: below,
        targetRgba: graded,
        width: width,
        height: height,
        spec: spec,
        localTimeSec: localTimeSec,
        layerOpacity: layerOpacity,
      );
    }
  }
  if (spec.exposureStops.abs() > 1e-9) {
    current = applyClipAdjustmentLayerToRgba8(
      rgba: current,
      width: width,
      height: height,
      spec: spec,
      localTimeSec: localTimeSec,
      layerOpacity: layerOpacity,
    );
  }
  if (preserveZeroAlpha) {
    final out = Uint8List.fromList(current);
    for (var i = 3; i < below.length; i += 4) {
      if (below[i] == 0) {
        out[i - 3] = below[i - 3];
        out[i - 2] = below[i - 2];
        out[i - 1] = below[i - 1];
        out[i] = 0;
      }
    }
    return out;
  }
  return current;
}

sealed class _OracleStep {
  const _OracleStep();
}

final class _OracleLeafStep extends _OracleStep {
  const _OracleLeafStep({
    required this.rgba,
    this.grade,
  });
  final Uint8List rgba;
  final Map<String, dynamic>? grade;
}

final class _OracleAdjStep extends _OracleStep {
  const _OracleAdjStep({
    required this.adjCfg,
    this.gradeCfg,
    this.localTimeSec = 0.0,
    this.opacity = 1.0,
  });
  final Map<String, dynamic> adjCfg;
  final Map<String, dynamic>? gradeCfg;
  final double localTimeSec;
  final double opacity;
}

Uint8List _referenceCompound({
  required int outW,
  required int outH,
  required List<num> innerBg,
  required List<_OracleStep> steps,
  Map<String, dynamic>? outerGrade,
}) {
  final bg = _bg8(innerBg);
  var inner = _solid(outW, outH, bg[0], bg[1], bg[2], bg[3]);
  for (final step in steps) {
    switch (step) {
      case _OracleLeafStep leaf:
        final y = _gPrime(leaf.rgba, leaf.grade);
        _over(inner, y);
      case _OracleAdjStep adj:
        inner = _oracleApplyAdj(
          below: inner,
          width: outW,
          height: outH,
          adjCfg: adj.adjCfg,
          gradeCfg: adj.gradeCfg,
          localTimeSec: adj.localTimeSec,
          layerOpacity: _q16(adj.opacity) / 65536.0,
          preserveZeroAlpha: true,
        );
    }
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

ProjectDocument _buildDoc({
  required List<Map<String, dynamic>> rootTracks,
  required List<Map<String, dynamic>> childTracks,
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 0],
  Q? duration,
  Q? childDuration,
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) {
  final dur = duration ?? Q.of(4);
  final cDur = childDuration ?? dur;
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
    'projectId': 'gb1-pec-inner-adj-compound-fixture',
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
      _sequenceJson(
        id: 'seq-child',
        background: childBackground,
        duration: cDur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        tracks: childTracks,
        canvasW: canvasW,
        canvasH: canvasH,
      ),
    ],
    'shots': <dynamic>[],
    'title': 'GB1 PEC Inner Adjustment Compound Fixture',
    'transitions': <dynamic>[],
  };
  return ProjectDocument.fromJson(json);
}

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

class _InnerAdjSampler {
  _InnerAdjSampler(this.leafFrames);

  final Map<String, ({int w, int h, Uint8List rgba})> leafFrames;
  static const int fallbackW = 8;
  static const int fallbackH = 8;
  int previewCalls = 0;
  int layerCalls = 0;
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
          // Placeholder frame for an adjustment clip if erroneously sampled.
          return _frame(fallbackW, fallbackH, _solid(fallbackW, fallbackH, 255, 0, 255, 255));
        }
      }
    }
    return _frame(fallbackW, fallbackH, _solid(fallbackW, fallbackH, 0, 0, 0, 0));
  }

  S1NativeCpuFrameSource source(
    ProjectDocument Function() doc, {
    bool withLayer = true,
    Map<String, Uint8List> snapshotBytes = const {},
  }) => S1NativeCpuFrameSource(
    liveDocument: doc,
    snapshotBytes: snapshotBytes,
    previewDocumentAt: (d, t) async {
      previewCalls++;
      return _resolveLayerDoc(d);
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

final _badLutReject = throwsA(
  isA<StudioException>().having(
    (e) => e.code,
    'code',
    'CLIP_COLOR_GRADE_LUT_INVALID',
  ),
);

final _badAdjReject = throwsA(
  isA<StudioException>().having(
    (e) => e.code,
    'code',
    'CLIP_ADJUSTMENT_LAYER_INVALID',
  ),
);

final _missingLayerReject = throwsA(
  isA<StudioException>().having(
    (e) => e.code,
    'code',
    'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED',
  ),
);

void main() {
  final leaf1Rgba = _solid(8, 8, 200, 90, 50, 255);
  final leafHalfRgba = _leftHalf(8, 8, 200, 90, 50, alpha: 255);
  final leaf2Rgba = _pipBox(8, 8, 40, 180, 230, alpha: 210);
  final leafMap = <String, ({int w, int h, Uint8List rgba})>{
    'leaf-v1': (w: 8, h: 8, rgba: leaf1Rgba),
    'leaf-half': (w: 8, h: 8, rgba: leafHalfRgba),
    'leaf-v2': (w: 8, h: 8, rgba: leaf2Rgba),
  };

  group('T1: single-leaf + inner upper-track adjustment & inner backgrounds', () {
    for (final bgEntry in [
      (name: 'transparent', bg: const <num>[0, 0, 0, 0]),
      (name: 'default opaque black', bg: const <num>[0, 0, 0, 1]),
      (name: 'colored opaque', bg: const <num>[0.2, 0.5, 0.9, 1]),
      (name: 'semi-transparent', bg: const <num>[0.2, 0.5, 0.9, 0.5]),
    ]) {
      test('T1: ${bgEntry.name} inner bg, exposure-only (no clipColorGrades)', () async {
        final doc = _buildDoc(
          childBackground: bgEntry.bg,
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
            ]),
          ],
          childTracks: [
            _videoTrackJson('vt-c0', 0, 'seq-child', [
              _clipJson('leaf-half', 'vt-c0', dur: Q.of(4)),
            ]),
            _videoTrackJson('vt-c1', 1, 'seq-child', [
              _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
            ]),
          ],
        );
        const adjCfg = <String, dynamic>{'adjustment': true, 'lift': 0.5};
        final sampler = _InnerAdjSampler(leafMap);
        final out = await _render(
          sampler.source(() => doc),
          _snapshot(adjustments: {'inner-adj': adjCfg}),
        );
        // inner-adj placeholder must NEVER be sampled as a media leaf.
        expect(sampler.sampledLeafIds, equals(['leaf-half']));
        final expectedInner = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: bgEntry.bg,
          steps: [
            _OracleLeafStep(rgba: leafHalfRgba),
            const _OracleAdjStep(adjCfg: adjCfg),
          ],
        );
        final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
          (rgba: expectedInner, opacityQ16: 65536),
        ]);
        expect(out.rgba, orderedEquals(expected));
      });
    }

    test('T1: full grade stack + exposure dedups lift & preserves alpha==0', () async {
      final doc = _buildDoc(
        childBackground: const [0, 0, 0, 0],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-half', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      const adjCfg = <String, dynamic>{'adjustment': true, 'lift': 0.35};
      final sampler = _InnerAdjSampler(leafMap);
      final out = await _render(
        sampler.source(() => doc),
        _snapshot(
          adjustments: {'inner-adj': adjCfg},
          grades: {'inner-adj': _adjLutGrade},
        ),
      );
      expect(sampler.sampledLeafIds, equals(['leaf-half']));
      final expectedInner = _referenceCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0, 0, 0, 0],
        steps: [
          _OracleLeafStep(rgba: leafHalfRgba),
          const _OracleAdjStep(adjCfg: adjCfg, gradeCfg: _adjLutGrade),
        ],
      );
      // Right half of expectedInner must remain strictly transparent (0,0,0,0).
      for (var y = 0; y < 8; y++) {
        for (var x = 4; x < 8; x++) {
          final i = (y * 8 + x) * 4;
          expect(expectedInner.sublist(i, i + 4), equals([0, 0, 0, 0]));
        }
      }
      final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
        (rgba: expectedInner, opacityQ16: 65536),
      ]);
      expect(out.rgba, orderedEquals(expected));
    });

    test('T1: enabled identity inner adjustment skips placeholder sampling (0-LSB)', () async {
      final doc = _buildDoc(
        childBackground: const [0, 0, 0, 0],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      const idAdj = <String, dynamic>{'adjustment': true, 'lift': 0.0};
      final sampler = _InnerAdjSampler(leafMap);
      final out = await _render(
        sampler.source(() => doc),
        _snapshot(adjustments: {'inner-adj': idAdj}),
      );
      expect(sampler.sampledLeafIds, equals(['leaf-v1']));
      expect(out.rgba, orderedEquals(leaf1Rgba));
    });
  });

  group('T2: multi-leaf + interleaved inner adjustments (below-only scope)', () {
    test('T2: T0 leaf1 -> T1 adj1 -> T2 leaf2 (PiP) -> T3 adj2 exact order', () async {
      final doc = _buildDoc(
        childBackground: const [0.1, 0.2, 0.3, 1],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj-1', 'vt-c1', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c2', 2, 'seq-child', [
            _clipJson('leaf-v2', 'vt-c2', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c3', 3, 'seq-child', [
            _clipJson('inner-adj-2', 'vt-c3', dur: Q.of(4)),
          ]),
        ],
      );
      const adj1 = <String, dynamic>{'adjustment': true, 'lift': 0.6};
      const adj2 = <String, dynamic>{'adjustment': true, 'lift': -0.25};
      final sampler = _InnerAdjSampler(leafMap);
      final out = await _render(
        sampler.source(() => doc),
        _snapshot(
          adjustments: {'inner-adj-1': adj1, 'inner-adj-2': adj2},
          grades: {
            'leaf-v1': _leaf1Grade,
            'inner-adj-1': _adjLutGrade,
            'leaf-v2': _leaf2Grade,
            'inner-adj-2': _adjWheelsGrade,
          },
        ),
      );
      expect(sampler.sampledLeafIds, equals(['leaf-v1', 'leaf-v2']));
      final expectedInner = _referenceCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0.1, 0.2, 0.3, 1],
        steps: [
          _OracleLeafStep(rgba: leaf1Rgba, grade: _leaf1Grade),
          const _OracleAdjStep(adjCfg: adj1, gradeCfg: _adjLutGrade),
          _OracleLeafStep(rgba: leaf2Rgba, grade: _leaf2Grade),
          const _OracleAdjStep(adjCfg: adj2, gradeCfg: _adjWheelsGrade),
        ],
      );
      // Verify non-commutativity: swapping adj1 after leaf2 produces different pixels.
      final wrongOrder = _referenceCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0.1, 0.2, 0.3, 1],
        steps: [
          _OracleLeafStep(rgba: leaf1Rgba, grade: _leaf1Grade),
          _OracleLeafStep(rgba: leaf2Rgba, grade: _leaf2Grade),
          const _OracleAdjStep(adjCfg: adj1, gradeCfg: _adjLutGrade),
          const _OracleAdjStep(adjCfg: adj2, gradeCfg: _adjWheelsGrade),
        ],
      );
      expect(expectedInner, isNot(orderedEquals(wrongOrder)));
      final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
        (rgba: expectedInner, opacityQ16: 65536),
      ]);
      expect(out.rgba, orderedEquals(expected));
    });

    test('T2: inner gap below adjustment grades opaque bg & leaves transparent bg clean', () async {
      for (final bg in [
        const <num>[0.2, 0.5, 0.8, 1],
        const <num>[0, 0, 0, 0],
      ]) {
        final doc = _buildDoc(
          childBackground: bg,
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
            ]),
          ],
          childTracks: [
            _videoTrackJson('vt-c0', 0, 'seq-child', [
              // Explicit gap [0, 2) at frame 3 (t = 0.3s); leaf starts at 2s.
              _gapJson('gap-c0', 'vt-c0', Q.of(0), Q.of(2)),
              _clipJson('leaf-v1', 'vt-c0', start: Q.of(2), dur: Q.of(2)),
            ]),
            _videoTrackJson('vt-c1', 1, 'seq-child', [
              _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
            ]),
            _videoTrackJson('vt-c2', 2, 'seq-child', [
              _clipJson('leaf-v2', 'vt-c2', dur: Q.of(4)),
            ]),
          ],
        );
        const adjCfg = <String, dynamic>{'adjustment': true, 'lift': 0.4};
        final sampler = _InnerAdjSampler(leafMap);
        final out = await _render(
          sampler.source(() => doc),
          _snapshot(
            adjustments: {'inner-adj': adjCfg},
            grades: {'inner-adj': _adjWheelsGrade},
          ),
        );
        expect(sampler.sampledLeafIds, equals(['leaf-v2']));
        final expectedInner = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: bg,
          steps: [
            const _OracleAdjStep(adjCfg: adjCfg, gradeCfg: _adjWheelsGrade),
            _OracleLeafStep(rgba: leaf2Rgba),
          ],
        );
        final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
          (rgba: expectedInner, opacityQ16: 65536),
        ]);
        expect(out.rgba, orderedEquals(expected));
      }
    });
  });

  group('T3: outer grade + offscreen group opacity + root upper adjustment', () {
    test('T3: full stack order on multi-track root with keyframed inner adj & 0.5 opacity', () async {
      var doc = _buildDoc(
        rootBackground: const [0.1, 0.3, 0.5, 1],
        childBackground: const [0, 0, 0, 0],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('root-adj', _v2Id, dur: Q.of(4)),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('leaf-v2', 'vt-c1', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c2', 2, 'seq-child', [
            _clipJson('inner-adj', 'vt-c2', dur: Q.of(4)),
          ]),
        ],
      );
      doc = _opacity(doc, 'inner-adj', Q.of(0), 0.5);
      doc = _opacity(doc, 'nest-1', Q.of(0), 0.5);

      // Frame 5 at 10 fps -> t = 0.5s; linear intensity curve 0 -> 1 over [0, 1] -> 0.5.
      final innerAdjCfg = <String, dynamic>{
        'adjustment': true,
        'lift': 0.8,
        'curve': {
          'points': [
            {'time': 0.0, 'value': 0.0},
            {'time': 1.0, 'value': 1.0},
          ],
        },
      };
      const rootAdjCfg = <String, dynamic>{'adjustment': true, 'lift': -0.3};
      final sampler = _InnerAdjSampler(leafMap);
      final out = await _render(
        sampler.source(() => doc),
        _snapshot(
          adjustments: {'inner-adj': innerAdjCfg, 'root-adj': rootAdjCfg},
          grades: {
            'leaf-v1': _leaf1Grade,
            'inner-adj': _adjWheelsGrade,
            'nest-1': _outerGrade,
            'root-adj': _adjLutGrade,
          },
        ),
        frame: 5,
      );
      expect(sampler.sampledLeafIds, equals(['leaf-v1', 'leaf-v2']));
      final expectedInner = _referenceCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0, 0, 0, 0],
        steps: [
          _OracleLeafStep(rgba: leaf1Rgba, grade: _leaf1Grade),
          _OracleLeafStep(rgba: leaf2Rgba),
          _OracleAdjStep(
            adjCfg: innerAdjCfg,
            gradeCfg: _adjWheelsGrade,
            localTimeSec: 0.5,
            opacity: 0.5,
          ),
        ],
        outerGrade: _outerGrade,
      );
      final belowRootAdj = _rootStack(8, 8, const [0.1, 0.3, 0.5, 1], [
        (rgba: expectedInner, opacityQ16: _q16(0.5)),
      ]);
      final expected = _oracleApplyAdj(
        below: belowRootAdj,
        width: 8,
        height: 8,
        adjCfg: rootAdjCfg,
        gradeCfg: _adjLutGrade,
        localTimeSec: 0.5,
        layerOpacity: 1.0,
        preserveZeroAlpha: false,
      );
      expect(out.rgba, orderedEquals(expected));
    });
  });

  group('T4: time range, rational fps, enable/disable, track mute & Undo/Redo', () {
    test('T4: inner adjustment active only inside [1, 3) (right-open boundary)', () async {
      final doc = _buildDoc(
        childBackground: const [0, 0, 0, 1],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _gapJson('gap-adj-pre', 'vt-c1', Q.of(0), Q.of(1)),
            _clipJson('inner-adj', 'vt-c1', start: Q.of(1), dur: Q.of(2)),
            _gapJson('gap-adj-post', 'vt-c1', Q.of(3), Q.of(1)),
          ]),
        ],
      );
      const adjCfg = <String, dynamic>{'adjustment': true, 'lift': 0.7};
      final snap = _snapshot(
        adjustments: {'inner-adj': adjCfg},
        grades: {'leaf-v1': _leaf1Grade},
      );
      final sampler = _InnerAdjSampler(leafMap);
      final src = sampler.source(() => doc);
      // 10 fps: frame 5 (0.5s) before, frame 15 (1.5s) inside, frame 30 (3.0s) right-open out.
      final before = await _render(src, snap, frame: 5);
      final inside = await _render(src, snap, frame: 15);
      final after = await _render(src, snap, frame: 30);

      final plainExpected = _referenceCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0, 0, 0, 1],
        steps: [_OracleLeafStep(rgba: leaf1Rgba, grade: _leaf1Grade)],
      );
      final adjExpected = _referenceCompound(
        outW: 8,
        outH: 8,
        innerBg: const [0, 0, 0, 1],
        steps: [
          _OracleLeafStep(rgba: leaf1Rgba, grade: _leaf1Grade),
          const _OracleAdjStep(adjCfg: adjCfg, localTimeSec: 0.5),
        ],
      );
      expect(before.rgba, orderedEquals(plainExpected));
      expect(inside.rgba, orderedEquals(adjExpected));
      expect(after.rgba, orderedEquals(plainExpected));
      expect(inside.rgba, isNot(orderedEquals(plainExpected)));
    });

    for (final rate in [
      (name: '24 fps', num: 24, den: 1, unit: 24, frame: 36),
      (name: '29.97 fps', num: 30000, den: 1001, unit: 30, frame: 45),
    ]) {
      test('T4: rational local time l1 = u1 - adj.start with compound offsets (${rate.name})', () async {
        final fps = FrameRate(rate.num, rate.den);
        Q f(int n) => fps.frameTime(BigInt.from(n));
        final u = rate.unit;
        final rootDur = f(4 * u);
        final childDur = f(6 * u);
        final nestStart = f(1 * u);
        final nestDur = f(2 * u);
        final nestSrcStart = f(2 * u);
        final adjStart = f(2 * u);
        final adjDur = f(3 * u);
        final doc = _buildDoc(
          duration: rootDur,
          childDuration: childDur,
          fpsNum: rate.num,
          fpsDen: rate.den,
          childBackground: const [0, 0, 0, 1],
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _gapJson('gap-r0-pre', _v1Id, Q.of(0), nestStart),
              _clipJson(
                'nest-1',
                _v1Id,
                start: nestStart,
                sourceStart: nestSrcStart,
                dur: nestDur,
                sourceKind: 'sequence',
                sourceId: 'seq-child',
              ),
              _gapJson('gap-r0-post', _v1Id, nestStart + nestDur, rootDur - (nestStart + nestDur)),
            ]),
          ],
          childTracks: [
            _videoTrackJson('vt-c0', 0, 'seq-child', [
              _clipJson('leaf-v1', 'vt-c0', dur: childDur),
            ]),
            _videoTrackJson('vt-c1', 1, 'seq-child', [
              _gapJson('gap-c1-pre', 'vt-c1', Q.of(0), adjStart),
              _clipJson('inner-adj', 'vt-c1', start: adjStart, dur: adjDur),
              _gapJson('gap-c1-post', 'vt-c1', adjStart + adjDur, childDur - (adjStart + adjDur)),
            ]),
          ],
        );
        final adjCfg = <String, dynamic>{
          'adjustment': true,
          'lift': 1.0,
          'curve': {
            'points': [
              {'time': 0.0, 'value': 0.0},
              {'time': 2.0, 'value': 1.0},
            ],
          },
        };
        final sampler = _InnerAdjSampler(leafMap);
        final out = await _render(
          sampler.source(() => doc),
          _snapshot(adjustments: {'inner-adj': adjCfg}),
          frame: rate.frame,
        );
        final t = f(rate.frame);
        final u1 = nestSrcStart + (t - nestStart);
        final l1 = u1 - adjStart;
        final expectedInner = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 1],
          steps: [
            _OracleLeafStep(rgba: leaf1Rgba),
            _OracleAdjStep(adjCfg: adjCfg, localTimeSec: l1.n / l1.d),
          ],
        );
        expect(out.rgba, orderedEquals(expectedInner));
      });
    }

    test('T4: disabled clip, muted track & Undo/Redo determinism (non-destructive)', () async {
      final enabledDoc = _buildDoc(
        childBackground: const [0, 0, 0, 1],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      final disabledDoc = _buildDoc(
        childBackground: const [0, 0, 0, 1],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4), enabled: false),
          ]),
        ],
      );
      final mutedDoc = _buildDoc(
        childBackground: const [0, 0, 0, 1],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ], muted: true),
        ],
      );
      final beforeJson = jsonEncode(enabledDoc.toJson());
      final snapOn = _snapshot(
        adjustments: {'inner-adj': const {'adjustment': true, 'lift': 0.5}},
        grades: {'leaf-v1': _leaf1Grade},
      );
      final snapOff = _snapshot(
        adjustments: {'inner-adj': const {'adjustment': true, 'lift': 0.0}},
        grades: {'leaf-v1': _leaf1Grade},
      );

      final rEnabled = await _render(_InnerAdjSampler(leafMap).source(() => enabledDoc), snapOn);
      final rDisabled = await _render(_InnerAdjSampler(leafMap).source(() => disabledDoc), snapOn);
      final rMuted = await _render(_InnerAdjSampler(leafMap).source(() => mutedDoc), snapOn);
      final rUndo = await _render(_InnerAdjSampler(leafMap).source(() => enabledDoc), snapOff);
      final rRedo = await _render(_InnerAdjSampler(leafMap).source(() => enabledDoc), snapOn);

      expect(rDisabled.rgba, orderedEquals(rUndo.rgba));
      expect(rMuted.rgba, orderedEquals(rUndo.rgba));
      expect(rRedo.rgba, orderedEquals(rEnabled.rgba));
      expect(rEnabled.rgba, isNot(orderedEquals(rUndo.rgba)));
      expect(jsonEncode(enabledDoc.toJson()), equals(beforeJson));
    });
  });

  group('T5: pre-sampling 0-sample Fail-Closed boundaries', () {
    test('T5: bottom-most visible child track adjustment rejected (0 samples)', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('inner-adj', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      final sampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(
          sampler.source(() => doc),
          _snapshot(adjustments: {'inner-adj': const {'adjustment': true, 'lift': 0.3}}),
        ),
        _nestReject,
      );
      expect(sampler.totalCalls, 0);
    });

    test('T5: masked inner adjustment renders (PEC 2-c3-b2)', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      final masked = await _render(
        _InnerAdjSampler(leafMap).source(() => doc),
        _snapshot(adjustments: {
          'inner-adj': const {'adjustment': true, 'lift': 0.3, 'mask': 'circle'},
        }),
      );
      final full = await _render(
        _InnerAdjSampler(leafMap).source(() => doc),
        _snapshot(adjustments: {
          'inner-adj': const {'adjustment': true, 'lift': 0.3},
        }),
      );
      expect(masked.rgba, isNot(orderedEquals(full.rgba)));
    });

    test('T5: inner adjustment motionMask and transform2d render; retime and non-1x rate rejected', () async {
      final baseDoc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      const adj = <String, dynamic>{'adjustment': true, 'lift': 0.2};
      final plain = await _render(_InnerAdjSampler(leafMap).source(() => baseDoc),
          _snapshot(adjustments: {'inner-adj': adj}));
      final motion = await _render(_InnerAdjSampler(leafMap).source(() => baseDoc),
          _snapshot(adjustments: {'inner-adj': adj},
              masks: {'inner-adj': const {'mask': 'circle'}}));
      expect(motion.rgba, isNot(orderedEquals(plain.rgba)));
      final retimeSampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(retimeSampler.source(() => baseDoc), _snapshot(
          adjustments: {'inner-adj': adj},
          retimes: {'inner-adj': const {'pecReverse': true}},
        )),
        _nestReject,
      );
      expect(retimeSampler.totalCalls, 0);
      final shifted = await _render(
        _InnerAdjSampler(leafMap).source(() => _transform(baseDoc, 'inner-adj', translateX: 2.0)),
        _snapshot(adjustments: {'inner-adj': adj}));
      expect(shifted.rgba, isNot(orderedEquals(plain.rgba)));
      final identityKeyframe = await _render(
        _InnerAdjSampler(leafMap).source(() =>
            _transform(baseDoc, 'inner-adj', keyframes: [(Q.of(0), 0.0)])),
        _snapshot(adjustments: {'inner-adj': adj}));
      expect(identityKeyframe.rgba, orderedEquals(plain.rgba));
      // non-1x linear speed
      final speedDoc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4), linearRate: Q.of(2)),
          ]),
        ],
      );
      final speedSampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(speedSampler.source(() => speedDoc), _snapshot(adjustments: {'inner-adj': adj})),
        _nestReject,
      );
      expect(speedSampler.totalCalls, 0);
    });

    test('T5: outer compoundId directly attached adjustment rejected (0 samples)', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
        ],
      );
      final sampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(
          sampler.source(() => doc),
          _snapshot(adjustments: {'nest-1': const {'adjustment': true, 'lift': 0.3}}),
        ),
        _nestReject,
      );
      expect(sampler.totalCalls, 0);
    });

    test('T5: malformed adjustment config & invalid LUT at opacity==0 rejected (0 samples)', () async {
      var doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-c1', dur: Q.of(4)),
          ]),
        ],
      );
      doc = _opacity(doc, 'inner-adj', Q.of(0), 0.0);

      final badAdjSampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(
          badAdjSampler.source(() => doc),
          _snapshot(adjustments: {'inner-adj': const {'adjustment': 'invalid'}}),
        ),
        _badAdjReject,
      );
      expect(badAdjSampler.totalCalls, 0);

      final badLutSampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(
          badLutSampler.source(() => doc),
          _snapshot(
            adjustments: {'inner-adj': const {'adjustment': true, 'lift': 0.0}},
            grades: {'inner-adj': _badLutGrade},
          ),
        ),
        _badLutReject,
      );
      expect(badLutSampler.totalCalls, 0);

      final missingLayerSampler = _InnerAdjSampler(leafMap);
      await expectLater(
        _render(
          missingLayerSampler.source(() => doc, withLayer: false),
          _snapshot(adjustments: {'inner-adj': const {'adjustment': true, 'lift': 0.2}}),
        ),
        _missingLayerReject,
      );
      expect(missingLayerSampler.totalCalls, 0);
    });
  });

  group('T6: Preview == Offline Export 0-LSB byte-exact parity', () {
    test('T6: multi-leaf + interleaved inner adjustment + outer grade + root adjustment', () async {
      var doc = _buildDoc(
        childBackground: const [0.15, 0.25, 0.35, 1],
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('root-adj', _v2Id, dur: Q.of(4)),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-c0', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c1', 1, 'seq-child', [
            _clipJson('inner-adj-1', 'vt-c1', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-c2', 2, 'seq-child', [
            _clipJson('leaf-v2', 'vt-c2', dur: Q.of(4)),
          ]),
        ],
      );
      doc = _opacity(doc, 'nest-1', Q.of(0), 0.75);
      final snap = _snapshot(
        adjustments: {
          'inner-adj-1': const {'adjustment': true, 'lift': 0.4},
          'root-adj': const {'adjustment': true, 'lift': -0.2},
        },
        grades: {
          'leaf-v1': _leaf1Grade,
          'inner-adj-1': _adjWheelsGrade,
          'leaf-v2': _leaf2Grade,
          'nest-1': _outerGrade,
          'root-adj': _adjLutGrade,
        },
      );
      final previewSampler = _InnerAdjSampler(leafMap);
      final previewComp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        nativeFrameSource: previewSampler.source(() => doc).call,
      );
      final previewOut = await previewComp.composePixels(
        ProgramCompositorInput(
          snapshot: snap,
          deliveryFrameIndex: 3,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      final unrelatedDoc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('unrelated-root', _v1Id, dur: Q.of(4)),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-c0', 0, 'seq-child', [
            _clipJson('unrelated-child', 'vt-c0', dur: Q.of(4)),
          ]),
        ],
      );
      final exportSampler = _InnerAdjSampler(leafMap);
      final exportComp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        nativeFrameSource: exportSampler.source(() => unrelatedDoc).call,
      );
      final exportOut = await exportComp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(
            adjustments: snap.clipAdjustmentLayersByClipId,
            grades: snap.clipColorGradesByClipId,
            fixedProjectJson: doc.toJson(),
          ),
          deliveryFrameIndex: 3,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(exportOut.width, previewOut.width);
      expect(exportOut.height, previewOut.height);
      expect(exportOut.rgba, orderedEquals(previewOut.rgba));
      expect(previewSampler.sampledLeafIds, equals(['leaf-v1', 'leaf-v2']));
      expect(exportSampler.sampledLeafIds, equals(['leaf-v1', 'leaf-v2']));
    });
  });
}
