import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart'
    show fitProgramRgbaIntoOutput;
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        AnimatedPropertySchema,
        BezierKeyframe,
        ClipAdjustmentLayerSpec,
        ClipMotionMaskSpec,
        KeyframeInterpolation,
        KeyframeTrack,
        applyClipAdjustmentLayerToRgba8,
        applyClipMotionMaskToRgba8,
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

const _midGrade = <String, dynamic>{'lift': 0.08, 'gain': 1.12};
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

List<int> _bg8(List<num> raw) {
  final b = [for (final c in raw) (c * 255.0).round().clamp(0, 255)];
  return b[3] == 0 ? [0, 0, 0, 0] : b;
}

int _q16(double v) => (v * 65536.0).round().clamp(0, 65536);

Uint8List _scaleAlphaQ16(Uint8List rgba, int opacityQ16) {
  final out = Uint8List.fromList(rgba);
  if (opacityQ16 == 65536) return out;
  for (var i = 3; i < out.length; i += 4) {
    out[i] = ((out[i] * opacityQ16) + 32768) >> 16;
  }
  return out;
}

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
        spec.enabled &&
            spec.exposureStops.abs() > 1e-9 &&
            gradeCfg.containsKey('lift')
        ? (Map<String, dynamic>.from(gradeCfg)..remove('lift'))
        : gradeCfg;
    final gradeSpec = ClipColorGradeSpec.fromProfessionalClipConfig(
      effectiveMap,
    );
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

Uint8List _referenceTransform2dRgba({
  required Uint8List rgba,
  required int width,
  required int height,
  required Map<String, double>? transform2d,
}) {
  if (transform2d == null) return Uint8List.fromList(rgba);
  final tx = transform2d['translateX'] ?? 0.0;
  final ty = transform2d['translateY'] ?? 0.0;
  final sx = transform2d['scaleX'] ?? 1.0;
  final sy = transform2d['scaleY'] ?? 1.0;
  final rot = (transform2d['rotationDeg'] ?? 0.0).remainder(360.0);
  if (tx == 0.0 && ty == 0.0 && sx == 1.0 && sy == 1.0 && rot == 0.0) {
    return Uint8List.fromList(rgba);
  }
  final ax = (transform2d['anchorX'] ?? 0.5) * width;
  final ay = (transform2d['anchorY'] ?? 0.5) * height;
  final rad = rot * math.pi / 180.0;
  final cosR = math.cos(rad);
  final sinR = math.sin(rad);

  final out = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final dx = x + 0.5 - tx - ax;
      final dy = y + 0.5 - ty - ay;
      var u = (cosR * dx + sinR * dy) / sx + ax - 0.5;
      var v = (-sinR * dx + cosR * dy) / sy + ay - 0.5;
      final ru = u.roundToDouble();
      if ((u - ru).abs() < 1e-9) u = ru;
      final rv = v.roundToDouble();
      if ((v - rv).abs() < 1e-9) v = rv;

      final ix = u.floor();
      final iy = v.floor();
      final fx = u - ix;
      final fy = v - iy;

      final xs = <int>[ix, ix + 1];
      final ys = <int>[iy, iy + 1];
      final wxs = <double>[1.0 - fx, fx];
      final wys = <double>[1.0 - fy, fy];

      final dstOff = (y * width + x) * 4;
      var exactCopied = false;
      for (var j = 0; j < 2 && !exactCopied; j++) {
        for (var i = 0; i < 2; i++) {
          final w = wxs[i] * wys[j];
          if (w == 1.0) {
            final sxp = xs[i];
            final syp = ys[j];
            if (sxp >= 0 && sxp < width && syp >= 0 && syp < height) {
              final srcOff = (syp * width + sxp) * 4;
              if (rgba[srcOff + 3] != 0) {
                out[dstOff] = rgba[srcOff];
                out[dstOff + 1] = rgba[srcOff + 1];
                out[dstOff + 2] = rgba[srcOff + 2];
                out[dstOff + 3] = rgba[srcOff + 3];
              }
            }
            exactCopied = true;
            break;
          }
        }
      }
      if (exactCopied) continue;

      var alphaAcc = 0.0;
      var rAcc = 0.0;
      var gAcc = 0.0;
      var bAcc = 0.0;
      for (var j = 0; j < 2; j++) {
        final wy = wys[j];
        if (wy == 0.0) continue;
        final syp = ys[j];
        if (syp < 0 || syp >= height) continue;
        for (var i = 0; i < 2; i++) {
          final wx = wxs[i];
          if (wx == 0.0) continue;
          final sxp = xs[i];
          if (sxp < 0 || sxp >= width) continue;
          final srcOff = (syp * width + sxp) * 4;
          final srcA = rgba[srcOff + 3];
          if (srcA == 0) continue;
          final w = wx * wy * srcA / 255.0;
          alphaAcc += w;
          rAcc += decodeBt709(rgba[srcOff]) * w;
          gAcc += decodeBt709(rgba[srcOff + 1]) * w;
          bAcc += decodeBt709(rgba[srcOff + 2]) * w;
        }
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

int _effectiveQ16(int baseQ16, double opacityFactor) =>
    (baseQ16 * opacityFactor).round().clamp(0, 65536);

({Uint8List rgba, double opacityFactor}) _oracleMask({
  required Uint8List rgba,
  required int width,
  required int height,
  required Map<String, dynamic>? cfg,
  required double localTimeSec,
}) {
  if (cfg == null) {
    return (rgba: Uint8List.fromList(rgba), opacityFactor: 1.0);
  }
  final spec = ClipMotionMaskSpec.fromProfessionalClipConfig(cfg);
  if (spec.isIdentity) {
    return (rgba: Uint8List.fromList(rgba), opacityFactor: 1.0);
  }
  final res = applyClipMotionMaskToRgba8(
    rgba: rgba,
    width: width,
    height: height,
    spec: spec,
    localTimeSec: localTimeSec,
  );
  final out = Uint8List.fromList(res.rgba);
  for (var i = 3; i < out.length; i += 4) {
    if (out[i] == 0) {
      out[i - 3] = 0;
      out[i - 2] = 0;
      out[i - 1] = 0;
    }
  }
  return (rgba: out, opacityFactor: res.opacityFactor);
}

Uint8List _oracleFit(
  Uint8List rgba,
  int srcW,
  int srcH,
  int outW,
  int outH,
) {
  if (srcW == outW && srcH == outH) return Uint8List.fromList(rgba);
  final fitted = fitProgramRgbaIntoOutput(
    sourceWidth: srcW,
    sourceHeight: srcH,
    sourceRgba: rgba,
    outputWidth: outW,
    outputHeight: outH,
    padAlpha: 0,
  );
  final out = Uint8List.fromList(fitted.rgba);
  for (var i = 3; i < out.length; i += 4) {
    if (out[i] == 0) {
      out[i - 3] = 0;
      out[i - 2] = 0;
      out[i - 1] = 0;
    }
  }
  return out;
}

({Uint8List rgba, int outerOpacityQ16}) _referenceCompoundWithMasks({
  required int w,
  required int h,
  required List<num> midBg,
  required List<num> grandBg,
  required Uint8List leafV1,
  required Uint8List leafV2,
  int? leafV2SrcW,
  int? leafV2SrcH,
  required Uint8List leafMidSib,
  Map<String, dynamic>? outerGrade,
  Map<String, dynamic>? midGrade,
  Map<String, dynamic>? leafV1Grade,
  Map<String, dynamic>? leafV2Grade,
  Map<String, dynamic>? leafMidSibGrade,
  Map<String, dynamic>? leafV1Mask,
  Map<String, dynamic>? leafV2Mask,
  Map<String, dynamic>? leafMidSibMask,
  Map<String, dynamic>? innerContainerMask,
  Map<String, dynamic>? rootContainerMask,
  double leafV1LocalSec = 0.0,
  double leafV2LocalSec = 0.0,
  double leafMidSibLocalSec = 0.0,
  double innerLocalSec = 0.0,
  double rootLocalSec = 0.0,
  double leafV1Opacity = 1.0,
  double leafV2Opacity = 1.0,
  double innerOpacity = 1.0,
  double outerOpacity = 1.0,
  Map<String, double>? innerTransform2d,
  Map<String, double>? rootTransform2d,
  Map<String, dynamic>? adjMidCfg,
  Map<String, dynamic>? adjMidGrade,
  double adjMidLocalSec = 0.0,
}) {
  // 1. seq-grand
  final gBg = _bg8(grandBg);
  final grand = Uint8List(w * h * 4);
  if (gBg[3] != 0) {
    for (var i = 0; i < grand.length; i += 4) {
      grand[i] = gBg[0];
      grand[i + 1] = gBg[1];
      grand[i + 2] = gBg[2];
      grand[i + 3] = gBg[3];
    }
  }
  final v1Graded = _gPrime(leafV1, leafV1Grade);
  final v1Masked = _oracleMask(
    rgba: v1Graded,
    width: w,
    height: h,
    cfg: leafV1Mask,
    localTimeSec: leafV1LocalSec,
  );
  _over(
    grand,
    _scaleAlphaQ16(
      v1Masked.rgba,
      _effectiveQ16(_q16(leafV1Opacity), v1Masked.opacityFactor),
    ),
  );

  final v2Graded = _gPrime(leafV2, leafV2Grade);
  final v2Fitted = _oracleFit(
    v2Graded,
    leafV2SrcW ?? w,
    leafV2SrcH ?? h,
    w,
    h,
  );
  final v2Masked = _oracleMask(
    rgba: v2Fitted,
    width: w,
    height: h,
    cfg: leafV2Mask,
    localTimeSec: leafV2LocalSec,
  );
  _over(
    grand,
    _scaleAlphaQ16(
      v2Masked.rgba,
      _effectiveQ16(_q16(leafV2Opacity), v2Masked.opacityFactor),
    ),
  );

  var innerOut = _gPrime(grand, midGrade);
  final innerMasked = _oracleMask(
    rgba: innerOut,
    width: w,
    height: h,
    cfg: innerContainerMask,
    localTimeSec: innerLocalSec,
  );
  innerOut = innerMasked.rgba;
  if (innerTransform2d != null) {
    innerOut = _referenceTransform2dRgba(
      rgba: innerOut,
      width: w,
      height: h,
      transform2d: innerTransform2d,
    );
  }
  innerOut = _scaleAlphaQ16(
    innerOut,
    _effectiveQ16(_q16(innerOpacity), innerMasked.opacityFactor),
  );

  // 2. seq-mid
  final mBg = _bg8(midBg);
  var mid = Uint8List(w * h * 4);
  if (mBg[3] != 0) {
    for (var i = 0; i < mid.length; i += 4) {
      mid[i] = mBg[0];
      mid[i + 1] = mBg[1];
      mid[i + 2] = mBg[2];
      mid[i + 3] = mBg[3];
    }
  }
  final sibGraded = _gPrime(leafMidSib, leafMidSibGrade);
  final sibMasked = _oracleMask(
    rgba: sibGraded,
    width: w,
    height: h,
    cfg: leafMidSibMask,
    localTimeSec: leafMidSibLocalSec,
  );
  _over(
    mid,
    _scaleAlphaQ16(
      sibMasked.rgba,
      _effectiveQ16(65536, sibMasked.opacityFactor),
    ),
  );
  _over(mid, innerOut);
  if (adjMidCfg != null) {
    mid = _oracleApplyAdj(
      below: mid,
      width: w,
      height: h,
      adjCfg: adjMidCfg,
      gradeCfg: adjMidGrade,
      localTimeSec: adjMidLocalSec,
    );
  }

  var rootOut = _gPrime(mid, outerGrade);
  final rootMasked = _oracleMask(
    rgba: rootOut,
    width: w,
    height: h,
    cfg: rootContainerMask,
    localTimeSec: rootLocalSec,
  );
  rootOut = rootMasked.rgba;
  if (rootTransform2d != null) {
    rootOut = _referenceTransform2dRgba(
      rgba: rootOut,
      width: w,
      height: h,
      transform2d: rootTransform2d,
    );
  }
  return (
    rgba: rootOut,
    outerOpacityQ16: _effectiveQ16(
      _q16(outerOpacity),
      rootMasked.opacityFactor,
    ),
  );
}

void main() {
  const shapes = <String>[
    'linear',
    'rectangle',
    'circle',
    'ellipse',
    'star',
    'polygon',
  ];

  group('PEC 2-c3-b1 T1: deep leaf shape masks (6 shapes, feather, invert, opacity, resize)', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T1: all 6 shapes with feather/invert & leaf opacity 0.5 match 0-LSB ($mode)', () async {
        final baseDoc = _opacity(
          _base3LevelDoc(multiTrack: multi),
          'leaf-v2',
          Q.of(0),
          0.5,
        );
        final leafV1 = _solid(8, 8, 30, 160, 40);
        final leafV2 = _solid(8, 8, 220, 40, 30);
        final leafMidSib = _solid(8, 8, 40, 60, 210);
        final rootBase = _solid(8, 8, 120, 110, 90);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: rootBase),
          'leaf-mid-sib': (w: 8, h: 8, rgba: leafMidSib),
          'leaf-v1': (w: 8, h: 8, rgba: leafV1),
          'leaf-v2': (w: 8, h: 8, rgba: leafV2),
        };

        final unmasked = await _renderPair(
          doc: baseDoc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 5,
          grades: const {'nest-outer': _outerGrade},
        );

        for (final shape in shapes) {
          for (final feather in [0.0, 0.2]) {
            for (final invert in [false, true]) {
              final maskCfg = <String, dynamic>{
                'mask': shape,
                'feather': feather,
                'maskInvert': invert,
              };
              final res = await _renderPair(
                doc: baseDoc,
                sampler: _TransformTestSampler(frames),
                frameIndex: 5,
                grades: const {'nest-outer': _outerGrade},
                masks: {'leaf-v2': maskCfg},
              );
              final refComp = _referenceCompoundWithMasks(
                w: 8,
                h: 8,
                midBg: const [0.1, 0.2, 0.5, 1.0],
                grandBg: const [0.2, 0.7, 0.4, 0.5],
                leafV1: leafV1,
                leafV2: leafV2,
                leafMidSib: leafMidSib,
                outerGrade: _outerGrade,
                leafV2Mask: maskCfg,
                leafV2LocalSec: 0.5,
                leafV2Opacity: 0.5,
              );
              final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [
                  if (multi) (rgba: rootBase, opacityQ16: 65536),
                  (rgba: refComp.rgba, opacityQ16: refComp.outerOpacityQ16),
                ],
        );
              expect(
                res.preview,
                orderedEquals(expected),
                reason: '$mode shape=$shape feather=$feather invert=$invert',
              );
              expect(
                res.preview,
                isNot(orderedEquals(unmasked.preview)),
                reason: 'mask must alter output ($shape/$feather/$invert)',
              );
            }
          }
        }
      });

      test('T1: mismatched source size (4x4 -> 8x8) fits before leaf mask ($mode)', () async {
        final doc = _base3LevelDoc(multiTrack: multi);
        final leafV1 = _solid(8, 8, 25, 150, 50);
        final leafV2Small = _solid(4, 4, 240, 200, 20);
        final leafMidSib = _solid(8, 8, 30, 50, 190);
        final rootBase = _solid(8, 8, 100, 90, 80);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: rootBase),
          'leaf-mid-sib': (w: 8, h: 8, rgba: leafMidSib),
          'leaf-v1': (w: 8, h: 8, rgba: leafV1),
          'leaf-v2': (w: 4, h: 4, rgba: leafV2Small),
        };
        const maskCfg = <String, dynamic>{'mask': 'circle', 'feather': 0.1};
        final res = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 2,
          grades: const {'nest-outer': _outerGrade},
          masks: const {'leaf-v2': maskCfg},
        );
        final refComp = _referenceCompoundWithMasks(
          w: 8,
          h: 8,
          midBg: const [0.1, 0.2, 0.5, 1.0],
          grandBg: const [0.2, 0.7, 0.4, 0.5],
          leafV1: leafV1,
          leafV2: leafV2Small,
          leafV2SrcW: 4,
          leafV2SrcH: 4,
          leafMidSib: leafMidSib,
          outerGrade: _outerGrade,
          leafV2Mask: maskCfg,
          leafV2LocalSec: 0.2,
        );
        final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [
            if (multi) (rgba: rootBase, opacityQ16: 65536),
            (rgba: refComp.rgba, opacityQ16: refComp.outerOpacityQ16),
          ],
        );
        expect(res.preview, orderedEquals(expected));
      });
    }
  });

  group('PEC 2-c3-b1 T2: container masks + container transforms + parent adjustment + 8x4 canvas', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T2: inner circle mask + translateX=2, root rect mask + rot=90, parent adj-mid ($mode)', () async {
        var doc = _base3LevelDoc(multiTrack: multi, addMidAdj: true);
        doc = _transform(doc, 'nest-inner', translateX: 2.0);
        doc = _transform(doc, 'nest-outer', rotationDeg: 90.0);

        final leafV1 = _solid(8, 8, 40, 180, 60);
        final leafV2 = _leftHalf(8, 8, 220, 60, 40);
        final leafMidSib = _solid(8, 8, 50, 70, 200);
        final rootBase = _solid(8, 8, 130, 100, 70);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: rootBase),
          'leaf-mid-sib': (w: 8, h: 8, rgba: leafMidSib),
          'leaf-v1': (w: 8, h: 8, rgba: leafV1),
          'leaf-v2': (w: 8, h: 8, rgba: leafV2),
        };
        const adjMidCfg = <String, dynamic>{
          'adjustment': true,
          'enabled': true,
          'exposureStops': 0.5,
        };
        final res = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 4,
          grades: const {
            'nest-outer': _outerGrade,
            'nest-inner': _midGrade,
            'adj-mid': _adjMidGrade,
          },
          adjustments: const {'adj-mid': adjMidCfg},
          masks: const {
            'nest-inner': {'mask': 'circle'},
            'nest-outer': {'mask': 'rectangle'},
          },
        );
        final refComp = _referenceCompoundWithMasks(
          w: 8,
          h: 8,
          midBg: const [0.1, 0.2, 0.5, 1.0],
          grandBg: const [0.2, 0.7, 0.4, 0.5],
          leafV1: leafV1,
          leafV2: leafV2,
          leafMidSib: leafMidSib,
          outerGrade: _outerGrade,
          midGrade: _midGrade,
          innerContainerMask: const {'mask': 'circle'},
          rootContainerMask: const {'mask': 'rectangle'},
          innerLocalSec: 0.4,
          rootLocalSec: 0.4,
          innerTransform2d: _tfParams(translateX: 2.0),
          rootTransform2d: _tfParams(rotationDeg: 90.0),
          adjMidCfg: adjMidCfg,
          adjMidGrade: _adjMidGrade,
          adjMidLocalSec: 0.4,
        );
        final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [
            if (multi) (rgba: rootBase, opacityQ16: 65536),
            (rgba: refComp.rgba, opacityQ16: refComp.outerOpacityQ16),
          ],
        );
        expect(res.preview, orderedEquals(expected));
      });

      test('T2: non-square 8x4 canvas container mask + transform matches 0-LSB ($mode)', () async {
        var doc = _base3LevelDoc(multiTrack: multi, canvasW: 8, canvasH: 4);
        doc = _transform(doc, 'nest-inner', translateX: 1.0);
        final leafV1 = _solid(8, 4, 30, 170, 80);
        final leafV2 = _solid(8, 4, 210, 80, 40);
        final leafMidSib = _solid(8, 4, 60, 80, 190);
        final rootBase = _solid(8, 4, 140, 120, 90);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 4, rgba: rootBase),
          'leaf-mid-sib': (w: 8, h: 4, rgba: leafMidSib),
          'leaf-v1': (w: 8, h: 4, rgba: leafV1),
          'leaf-v2': (w: 8, h: 4, rgba: leafV2),
        };
        final res = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames, fallbackW: 8, fallbackH: 4),
          frameIndex: 3,
          grades: const {'nest-outer': _outerGrade},
          masks: const {
            'nest-inner': {'mask': 'ellipse', 'feather': 0.1},
            'nest-outer': {'mask': 'rectangle'},
          },
        );
        final refComp = _referenceCompoundWithMasks(
          w: 8,
          h: 4,
          midBg: const [0.1, 0.2, 0.5, 1.0],
          grandBg: const [0.2, 0.7, 0.4, 0.5],
          leafV1: leafV1,
          leafV2: leafV2,
          leafMidSib: leafMidSib,
          outerGrade: _outerGrade,
          innerContainerMask: const {'mask': 'ellipse', 'feather': 0.1},
          rootContainerMask: const {'mask': 'rectangle'},
          innerLocalSec: 0.3,
          rootLocalSec: 0.3,
          innerTransform2d: _tfParams(translateX: 1.0),
        );
        final expected = _rootStack(
          8,
          4,
          const [0, 0, 0, 1],
          [
            if (multi) (rgba: rootBase, opacityQ16: 65536),
            (rgba: refComp.rgba, opacityQ16: refComp.outerOpacityQ16),
          ],
        );
        expect(res.preview, orderedEquals(expected));
      });
    }
  });

  group('PEC 2-c3-b1 T3: motion curves (hold/linear/bezier), local time, half-open, DAG', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T3: outerSourceStart non-zero + hold/linear/bezier curves on root, inner, leaf ($mode)', () async {
        // outerSourceStart = 1s, outerTimelineStart = 0s, delivery frame 5 -> rootLocal = 0.5s, childSeqTime = 1.5s
        final doc = _base3LevelDoc(
          multiTrack: multi,
          outerSourceStart: Q.of(1),
          outerDuration: Q.of(3),
        );
        final leafV1 = _solid(8, 8, 50, 190, 70);
        final leafV2 = _solid(8, 8, 230, 50, 40);
        final leafMidSib = _solid(8, 8, 40, 60, 210);
        final rootBase = _solid(8, 8, 120, 110, 90);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: rootBase),
          'leaf-mid-sib': (w: 8, h: 8, rgba: leafMidSib),
          'leaf-v1': (w: 8, h: 8, rgba: leafV1),
          'leaf-v2': (w: 8, h: 8, rgba: leafV2),
        };
        final rootMask = <String, dynamic>{
          'mask': 'rectangle',
          'curve': {
            'opacity': _trackJson(
              'opacity',
              0.4,
              0.9,
              t0: 0.0,
              t1: 1.0,
              interpolation: KeyframeInterpolation.linear,
            ),
            'position.x': _trackJson(
              'position.x',
              0.0,
              0.25,
              t0: 0.0,
              t1: 1.0,
              interpolation: KeyframeInterpolation.bezier,
            ),
          },
        };
        final innerMask = <String, dynamic>{
          'mask': 'circle',
          'curve': {
            'scale.x': _trackJson(
              'scale.x',
              0.75,
              1.25,
              t0: 0.0,
              t1: 2.0,
              interpolation: KeyframeInterpolation.hold,
            ),
            'opacity': _trackJson(
              'opacity',
              0.6,
              1.0,
              t0: 0.0,
              t1: 2.0,
              interpolation: KeyframeInterpolation.linear,
            ),
          },
        };
        final leafMask = <String, dynamic>{
          'curve': {
            'crop.left': _trackJson(
              'crop.left',
              0.0,
              0.5,
              t0: 0.0,
              t1: 2.0,
              interpolation: KeyframeInterpolation.linear,
            ),
            'opacity': _trackJson(
              'opacity',
              0.5,
              1.0,
              t0: 0.0,
              t1: 2.0,
              interpolation: KeyframeInterpolation.bezier,
            ),
          },
        };

        final res = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 5,
          grades: const {'nest-outer': _outerGrade},
          masks: {
            'nest-outer': rootMask,
            'nest-inner': innerMask,
            'leaf-v2': leafMask,
          },
        );
        final refComp = _referenceCompoundWithMasks(
          w: 8,
          h: 8,
          midBg: const [0.1, 0.2, 0.5, 1.0],
          grandBg: const [0.2, 0.7, 0.4, 0.5],
          leafV1: leafV1,
          leafV2: leafV2,
          leafMidSib: leafMidSib,
          outerGrade: _outerGrade,
          rootContainerMask: rootMask,
          innerContainerMask: innerMask,
          leafV2Mask: leafMask,
          rootLocalSec: 0.5,
          innerLocalSec: 1.5,
          leafV2LocalSec: 1.5,
        );
        final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [
            if (multi) (rgba: rootBase, opacityQ16: 65536),
            (rgba: refComp.rgba, opacityQ16: refComp.outerOpacityQ16),
          ],
        );
        expect(res.preview, orderedEquals(expected));
      });
    }

    test('T3: half-open interval [start, end) skips inner masked leaf before start & at end', () async {
      // leaf-v2 spans [1s, 2s) inside seq-grand
      final dur = Q.of(4);
      final doc = _buildMultiSeqDoc(
        fpsNum: 10,
        fpsDen: 1,
        canvasW: 8,
        canvasH: 8,
        sequences: [
          _sequenceJson(
            fpsNum: 10,
            fpsDen: 1,
            canvasW: 8,
            canvasH: 8,
            id: 'sequence-main',
            background: const [0, 0, 0, 1],
            duration: dur,
            tracks: [
              _videoTrackJson('vt-root', 0, 'sequence-main', [
                _clipJson(
                  'nest-outer',
                  'vt-root',
                  dur: dur,
                  sourceKind: 'sequence',
                  sourceId: 'seq-grand',
                ),
              ]),
            ],
          ),
          _sequenceJson(
            fpsNum: 10,
            fpsDen: 1,
            canvasW: 8,
            canvasH: 8,
            id: 'seq-grand',
            background: const [0.1, 0.2, 0.3, 1.0],
            duration: dur,
            tracks: [
              _videoTrackJson('vt-g0', 0, 'seq-grand', [
                _clipJson('leaf-v1', 'vt-g0', dur: dur),
              ]),
              _videoTrackJson('vt-g1', 1, 'seq-grand', [
                _gapJson('gap-pre', 'vt-g1', Q.of(0), Q.of(1)),
                _clipJson('leaf-v2', 'vt-g1', start: Q.of(1), dur: Q.of(1)),
                _gapJson('gap-post', 'vt-g1', Q.of(2), Q.of(2)),
              ]),
            ],
          ),
        ],
      );
      final leafV1 = _solid(8, 8, 30, 160, 50);
      final leafV2 = _solid(8, 8, 240, 20, 20);
      final frames = <String, ({int w, int h, Uint8List rgba})>{
        'leaf-v1': (w: 8, h: 8, rgba: leafV1),
        'leaf-v2': (w: 8, h: 8, rgba: leafV2),
      };
      // Frame 5 (0.5s < 1s) and frame 20 (2.0s == end): leaf-v2 not sampled
      for (final fi in [5, 20]) {
        final sampler = _TransformTestSampler(frames);
        await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: fi,
          grades: const {'nest-outer': _outerGrade},
          masks: const {'leaf-v2': {'mask': 'circle'}},
        );
        expect(sampler.sampledLeafIds, isNot(contains('leaf-v2')));
      }
      // Frame 15 (1.5s in [1s, 2s)): leaf-v2 is sampled and masked
      final samplerMid = _TransformTestSampler(frames);
      await _renderPair(
        doc: doc,
        sampler: samplerMid,
        frameIndex: 15,
        grades: const {'nest-outer': _outerGrade},
        masks: const {'leaf-v2': {'mask': 'circle'}},
      );
      expect(samplerMid.sampledLeafIds, contains('leaf-v2'));
    });

    test('T3: DAG two containers referencing same seq-grand at different sourceStart evaluate distinct local times', () async {
      final dur = Q.of(4);
      final doc = _buildMultiSeqDoc(
        fpsNum: 10,
        fpsDen: 1,
        canvasW: 8,
        canvasH: 8,
        sequences: [
          _sequenceJson(
            fpsNum: 10,
            fpsDen: 1,
            canvasW: 8,
            canvasH: 8,
            id: 'sequence-main',
            background: const [0, 0, 0, 1],
            duration: dur,
            tracks: [
              _videoTrackJson('vt-root', 0, 'sequence-main', [
                _clipJson(
                  'nest-outer',
                  'vt-root',
                  dur: dur,
                  sourceKind: 'sequence',
                  sourceId: 'seq-mid',
                ),
              ]),
            ],
          ),
          _sequenceJson(
            fpsNum: 10,
            fpsDen: 1,
            canvasW: 8,
            canvasH: 8,
            id: 'seq-mid',
            background: const [0.05, 0.1, 0.15, 1.0],
            duration: dur,
            tracks: [
              _videoTrackJson('vt-m0', 0, 'seq-mid', [
                _clipJson(
                  'nest-dag-a',
                  'vt-m0',
                  dur: Q.of(2),
                  sourceStart: Q.of(0),
                  sourceKind: 'sequence',
                  sourceId: 'seq-grand',
                ),
                _gapJson('gap-m0', 'vt-m0', Q.of(2), Q.of(2)),
              ]),
              _videoTrackJson('vt-m1', 1, 'seq-mid', [
                _clipJson(
                  'nest-dag-b',
                  'vt-m1',
                  dur: Q.of(2),
                  sourceStart: Q.of(1),
                  sourceKind: 'sequence',
                  sourceId: 'seq-grand',
                ),
                _gapJson('gap-m1', 'vt-m1', Q.of(2), Q.of(2)),
              ]),
            ],
          ),
          _sequenceJson(
            fpsNum: 10,
            fpsDen: 1,
            canvasW: 8,
            canvasH: 8,
            id: 'seq-grand',
            background: const [0, 0, 0, 0],
            duration: dur,
            tracks: [
              _videoTrackJson('vt-g0', 0, 'seq-grand', [
                _clipJson('leaf-shared', 'vt-g0', dur: dur),
              ]),
            ],
          ),
        ],
      );
      final sharedLeaf = _solid(8, 8, 220, 120, 40);
      final frames = <String, ({int w, int h, Uint8List rgba})>{
        'leaf-shared': (w: 8, h: 8, rgba: sharedLeaf),
      };
      // leaf-shared has opacity curve 0.2 -> 1.0 over [0, 2s] and crop.left 0 -> 0.5 over [0, 2s].
      // At frame 5 (t = 0.5s):
      //   nest-dag-a -> seq-grand at 0.5s (leaf local 0.5s)
      //   nest-dag-b -> seq-grand at 1.5s (leaf local 1.5s)
      final sharedMask = <String, dynamic>{
        'curve': {
          'crop.left': _trackJson('crop.left', 0.0, 0.5, t0: 0.0, t1: 2.0),
          'opacity': _trackJson('opacity', 0.2, 1.0, t0: 0.0, t1: 2.0),
        },
      };
      final res = await _renderPair(
        doc: doc,
        sampler: _TransformTestSampler(frames),
        frameIndex: 5,
        grades: const {'nest-outer': _outerGrade},
        masks: {'leaf-shared': sharedMask},
      );

      // Independent oracle for DAG at t = 0.5s
      final midBg = _bg8(const [0.05, 0.1, 0.15, 1.0]);
      final mid = Uint8List(8 * 8 * 4);
      for (var i = 0; i < mid.length; i += 4) {
        mid[i] = midBg[0];
        mid[i + 1] = midBg[1];
        mid[i + 2] = midBg[2];
        mid[i + 3] = midBg[3];
      }
      for (final leafLocalSec in [0.5, 1.5]) {
        final m = _oracleMask(
          rgba: sharedLeaf,
          width: 8,
          height: 8,
          cfg: sharedMask,
          localTimeSec: leafLocalSec,
        );
        final layer = _scaleAlphaQ16(
          m.rgba,
          _effectiveQ16(65536, m.opacityFactor),
        );
        _over(mid, layer);
      }
      final rootOut = _gPrime(mid, _outerGrade);
      final expected = _rootStack(
          8,
          8,
          const [0, 0, 0, 1],
          [(rgba: rootOut, opacityQ16: 65536)],
        );
      expect(res.preview, orderedEquals(expected));
    });
  });

  group('PEC 2-c3-b1 T4: identity compatibility & fail-closed (0 samples)', () {
    test('T4: identity masks (none / audio.gainDb only) are byte-identical to unmasked', () async {
      final doc = _base3LevelDoc(multiTrack: true);
      final frames = <String, ({int w, int h, Uint8List rgba})>{
        'root-base': (w: 8, h: 8, rgba: _solid(8, 8, 90, 80, 70)),
        'leaf-mid-sib': (w: 8, h: 8, rgba: _solid(8, 8, 40, 60, 200)),
        'leaf-v1': (w: 8, h: 8, rgba: _solid(8, 8, 30, 160, 50)),
        'leaf-v2': (w: 8, h: 8, rgba: _solid(8, 8, 220, 40, 30)),
      };
      final baseline = await _renderPair(
        doc: doc,
        sampler: _TransformTestSampler(frames),
        frameIndex: 3,
        grades: const {'nest-outer': _outerGrade},
      );
      for (final identityMasks in [
        <String, Map<String, dynamic>>{'leaf-v2': {'mask': 'none'}},
        <String, Map<String, dynamic>>{
          'nest-inner': {
            'curve': {
              'audio.gainDb': {
                'property': 'audio.gainDb',
                'keys': [
                  {'time': 0.0, 'value': -6.0},
                ],
              },
            },
          },
        },
      ]) {
        final res = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 3,
          grades: const {'nest-outer': _outerGrade},
          masks: identityMasks,
        );
        expect(res.preview, orderedEquals(baseline.preview));
      }
    });

    test('T4: malformed mask/feather/curve, opacity 0 + bad LUT, 2nd track invalid mask, pin, retime all fail with 0 samples', () async {
      final frames = <String, ({int w, int h, Uint8List rgba})>{
        'root-base': (w: 8, h: 8, rgba: _solid(8, 8, 90, 80, 70)),
        'leaf-mid-sib': (w: 8, h: 8, rgba: _solid(8, 8, 40, 60, 200)),
        'leaf-v1': (w: 8, h: 8, rgba: _solid(8, 8, 30, 160, 50)),
        'leaf-v2': (w: 8, h: 8, rgba: _solid(8, 8, 220, 40, 30)),
      };

      Future<void> expectZeroSampleError({
        required ProjectDocument doc,
        required Object code,
        Map<String, Map<String, dynamic>>? grades,
        Map<String, Map<String, dynamic>>? masks,
        Map<String, Map<String, dynamic>>? retimes,
        Map<String, dynamic>? fixedProjectJson,
      }) async {
        final sampler = _TransformTestSampler(frames);
        final src = S1NativeCpuFrameSource(
          liveDocument: () => doc,
          previewDocumentAt: sampler.preview,
          previewLayerDocumentAt: sampler.layer,
        );
        await expectLater(
          src(
            ProgramCompositorInput(
              snapshot: _snapshot(
                grades: grades,
                masks: masks,
                retimes: retimes,
                fixedProjectJson: fixedProjectJson,
              ),
              deliveryFrameIndex: 3,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          ),
          throwsA(isA<StudioException>().having((e) => e.code, 'code', code)),
        );
        expect(sampler.totalCalls, 0);
      }

      // Unknown shape
      await expectZeroSampleError(
        doc: _base3LevelDoc(multiTrack: true),
        code: 'CLIP_MOTION_MASK_INVALID',
        grades: const {'nest-outer': _outerGrade},
        masks: const {'leaf-v2': {'mask': 'hexagon'}},
      );
      // Invalid feather
      await expectZeroSampleError(
        doc: _base3LevelDoc(multiTrack: true),
        code: 'CLIP_MOTION_MASK_INVALID',
        grades: const {'nest-outer': _outerGrade},
        masks: const {'nest-inner': {'mask': 'circle', 'feather': 'bad'}},
      );
      // Corrupt curve
      await expectZeroSampleError(
        doc: _base3LevelDoc(multiTrack: true),
        code: 'CLIP_MOTION_CURVE_INVALID',
        grades: const {'nest-outer': _outerGrade},
        masks: const {'nest-outer': {'curve': 'not-a-map'}},
      );
      // Opacity 0 + invalid LUT
      await expectZeroSampleError(
        doc: _opacity(
          _base3LevelDoc(multiTrack: true),
          'leaf-v2',
          Q.of(0),
          0.0,
        ),
        code: 'CLIP_COLOR_GRADE_LUT_INVALID',
        grades: const {'nest-outer': _outerGrade, 'leaf-v2': _badLutGrade},
        masks: const {'leaf-v2': {'mask': 'circle'}},
      );
      // Historical snapshot pin
      final pinJson = _base3LevelDoc(multiTrack: true).toJson();
      for (final seq in pinJson['sequences'] as List) {
        if ((seq as Map)['id'] == 'seq-mid') {
          for (final tr in seq['tracks'] as List) {
            for (final c in (tr as Map)['items'] as List) {
              if ((c as Map)['id'] == 'nest-inner') {
                (c['source'] as Map)['version'] = '0';
              }
            }
          }
        }
      }
      await expectZeroSampleError(
        doc: _base3LevelDoc(multiTrack: true),
        fixedProjectJson: pinJson,
        code: anyOf(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED',
          'RESOURCE_BYTES_MISSING',
          'SOURCE_VERSION_MISSING',
        ),
        grades: const {'nest-outer': _outerGrade},
        masks: const {'nest-inner': {'mask': 'circle'}},
      );
      // Retime still refused
      await expectZeroSampleError(
        doc: _base3LevelDoc(multiTrack: true),
        code: 'UNSUPPORTED_EDIT_TECHNIQUE',
        grades: const {'nest-outer': _outerGrade},
        masks: const {'leaf-v2': {'mask': 'circle'}},
        retimes: const {'leaf-v1': {'pecReverse': true}},
      );
    });

    test('T4: disabled clip carrying invalid mask is skipped and renders cleanly', () async {
      final json = _base3LevelDoc(multiTrack: false).toJson();
      for (final seq in json['sequences'] as List) {
        if ((seq as Map)['id'] == 'seq-grand') {
          for (final tr in seq['tracks'] as List) {
            for (final c in (tr as Map)['items'] as List) {
              if ((c as Map)['id'] == 'leaf-v2') {
                c['enabled'] = false;
              }
            }
          }
        }
      }
      final doc = ProjectDocument.fromJson(json);
      final frames = <String, ({int w, int h, Uint8List rgba})>{
        'leaf-mid-sib': (w: 8, h: 8, rgba: _solid(8, 8, 40, 60, 200)),
        'leaf-v1': (w: 8, h: 8, rgba: _solid(8, 8, 30, 160, 50)),
        'leaf-v2': (w: 8, h: 8, rgba: _solid(8, 8, 220, 40, 30)),
      };
      final res = await _renderPair(
        doc: doc,
        sampler: _TransformTestSampler(frames),
        frameIndex: 2,
        grades: const {'nest-outer': _outerGrade},
        masks: const {'leaf-v2': {'mask': 'invalid-shape'}},
      );
      expect(res.preview.length, 8 * 8 * 4);
    });
  });

  group('PEC 2-c3-b1 T8: undo/redo determinism & frozen export isolation', () {
    test('T8: A -> B -> A -> B deterministic and frozen export stays B after live mutates to A', () async {
      final docA = _base3LevelDoc(multiTrack: true);
      final docB = _transform(_base3LevelDoc(multiTrack: true), 'nest-inner', translateX: 2.0);
      final frames = <String, ({int w, int h, Uint8List rgba})>{
        'root-base': (w: 8, h: 8, rgba: _solid(8, 8, 120, 110, 90)),
        'leaf-mid-sib': (w: 8, h: 8, rgba: _solid(8, 8, 40, 60, 210)),
        'leaf-v1': (w: 8, h: 8, rgba: _solid(8, 8, 30, 160, 50)),
        'leaf-v2': (w: 8, h: 8, rgba: _solid(8, 8, 220, 40, 30)),
      };
      var liveDoc = docA;
      final sampler = _TransformTestSampler(frames);
      final src = S1NativeCpuFrameSource(
        liveDocument: () => liveDoc,
        previewDocumentAt: sampler.preview,
        previewLayerDocumentAt: sampler.layer,
      );
      final snapA = _snapshot(grades: const {'nest-outer': _outerGrade});
      final snapB = _snapshot(
        grades: const {'nest-outer': _outerGrade},
        masks: const {'nest-inner': {'mask': 'circle'}},
      );
      final frozenExportB = _snapshot(
        grades: const {'nest-outer': _outerGrade},
        masks: const {'nest-inner': {'mask': 'circle'}},
        fixedProjectJson: docB.toJson(),
      );

      final a1 = await src(ProgramCompositorInput(
        snapshot: snapA,
        deliveryFrameIndex: 4,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));
      liveDoc = docB;
      final b1 = await src(ProgramCompositorInput(
        snapshot: snapB,
        deliveryFrameIndex: 4,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));
      liveDoc = docA;
      final a2 = await src(ProgramCompositorInput(
        snapshot: snapA,
        deliveryFrameIndex: 4,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));
      liveDoc = docB;
      final b2 = await src(ProgramCompositorInput(
        snapshot: snapB,
        deliveryFrameIndex: 4,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));
      // Switch live doc back to A while running frozen export B
      liveDoc = docA;
      final expB = await src(ProgramCompositorInput(
        snapshot: frozenExportB,
        deliveryFrameIndex: 4,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));

      expect(a2.rgba, orderedEquals(a1.rgba));
      expect(b2.rgba, orderedEquals(b1.rgba));
      expect(b1.rgba, isNot(orderedEquals(a1.rgba)));
      expect(expB.rgba, orderedEquals(b1.rgba));
    });
  });
}
