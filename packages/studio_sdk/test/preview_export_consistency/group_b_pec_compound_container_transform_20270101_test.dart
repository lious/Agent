import 'dart:convert';
import 'dart:math' as math;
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

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';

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

const _leafGradeA = <String, dynamic>{'saturation': 0.0};
const _leafGradeB = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
};
const _midGrade = <String, dynamic>{'lift': 0.08, 'gain': 1.12};
const _outerGrade = <String, dynamic>{'lift': -0.06, 'gain': 0.88};
const _adjGrandGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
  'lift': 0.15,
};
const _adjMidGrade = <String, dynamic>{
  'lift': -0.04,
  'gain': 1.18,
  'saturation': 1.2,
};
const _adjRootGrade = <String, dynamic>{'gain': 0.9, 'saturation': 0.6};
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

Uint8List _topLeftBox(int w, int h, int r, int g, int b, {int alpha = 255}) {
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

Uint8List _rightHalf(int w, int h, int r, int g, int b, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x >= w ~/ 2) {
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

sealed class _OracleStep {
  const _OracleStep();
}

final class _OracleLeafStep extends _OracleStep {
  const _OracleLeafStep({required this.rgba, this.grade});
  final Uint8List rgba;
  final Map<String, dynamic>? grade;
}

final class _OracleAdjStep extends _OracleStep {
  const _OracleAdjStep({
    required this.adjCfg,
    this.gradeCfg,
    this.localTimeSec = 0.0,
  });
  final Map<String, dynamic> adjCfg;
  final Map<String, dynamic>? gradeCfg;
  final double localTimeSec;
}

final class _OracleNestedStep extends _OracleStep {
  const _OracleNestedStep({
    required this.innerBg,
    required this.steps,
    this.grade,
    this.transform2d,
    this.opacity = 1.0,
  });
  final List<num> innerBg;
  final List<_OracleStep> steps;
  final Map<String, dynamic>? grade;
  final Map<String, double>? transform2d;
  final double opacity;
}

/// Independent reference implementation of Section 3.5 offscreen container
/// inverse bilinear transform2d (linear-light premultiplied alpha).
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

Uint8List _referenceCompound({
  required int outW,
  required int outH,
  required List<num> innerBg,
  required List<_OracleStep> steps,
  Map<String, dynamic>? outerGrade,
  Map<String, double>? rootTransform2d,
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
          layerOpacity: _q16(1.0) / 65536.0,
          preserveZeroAlpha: true,
        );
      case _OracleNestedStep nested:
        var childRgba = _referenceCompound(
          outW: outW,
          outH: outH,
          innerBg: nested.innerBg,
          steps: nested.steps,
          outerGrade: nested.grade,
          rootTransform2d: nested.transform2d,
        );
        childRgba = _scaleAlphaQ16(childRgba, _q16(nested.opacity));
        _over(inner, childRgba);
    }
  }
  inner = _gPrime(inner, outerGrade);
  if (rootTransform2d != null) {
    inner = _referenceTransform2dRgba(
      rgba: inner,
      width: outW,
      height: outH,
      transform2d: rootTransform2d,
    );
  }
  return inner;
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
    this.applyLeafTransform = false,
  });

  final Map<String, ({int w, int h, Uint8List rgba})> leafFrames;
  final int fallbackW;
  final int fallbackH;
  final bool applyLeafTransform;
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
      var rgba = Uint8List.fromList(entry.rgba);
      if (applyLeafTransform && clip != null) {
        final tf = clipTransform2d(json, clip, Q.of(0));
        if (tf != null) {
          rgba = _referenceTransform2dRgba(
            rgba: rgba,
            width: entry.w,
            height: entry.h,
            transform2d: tf,
          );
        }
      }
      return _frame(entry.w, entry.h, rgba);
    }
    return _frame(
      fallbackW,
      fallbackH,
      _solid(fallbackW, fallbackH, 0, 0, 0, 0),
    );
  }
}

bool _docHasTransformForClip(Map<String, dynamic> docJson, String clipId) {
  final effects = docJson['effects'] as List? ?? const [];
  for (final raw in effects) {
    if (raw is! Map) continue;
    final owner = raw['owner'];
    if (owner is Map &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId &&
        raw['type'] == 'transform2d') {
      return true;
    }
  }
  return false;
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

void main() {
  final rootBaseRgba = _solid(8, 8, 30, 60, 110);
  final midSibRgba = _leftHalf(8, 8, 50, 170, 90);
  final leaf1Rgba = _topLeftBox(8, 8, 220, 70, 40);
  final leaf2Rgba = _rightHalf(8, 8, 40, 130, 230, alpha: 180);
  final leafFrames = <String, ({int w, int h, Uint8List rgba})>{
    'root-base': (w: 8, h: 8, rgba: rootBaseRgba),
    'leaf-mid-sib': (w: 8, h: 8, rgba: midSibRgba),
    'leaf-v1': (w: 8, h: 8, rgba: leaf1Rgba),
    'leaf-v2': (w: 8, h: 8, rgba: leaf2Rgba),
  };

  group('T1: intermediate container integer translate & semi-transparent bg', () {
    for (final multi in [false, true]) {
      test(
        'T1: nest-inner translateX=2 shifts seq-grand + bg (${multi ? 'multi' : 'single'})',
        () async {
          const midBg = <num>[0.1, 0.2, 0.5, 1.0];
          const grandBg = <num>[0.2, 0.7, 0.4, 0.5];
          final doc = _transform(
            _base3LevelDoc(multiTrack: multi, midBg: midBg, grandBg: grandBg),
            'nest-inner',
            translateX: 2.0,
          );
          final grades = <String, Map<String, dynamic>>{
            'leaf-v1': _leafGradeA,
            'leaf-v2': _leafGradeB,
            'nest-inner': _midGrade,
            'nest-outer': _outerGrade,
          };
          final sampler = _TransformTestSampler(leafFrames);
          final pair = await _renderPair(
            doc: doc,
            sampler: sampler,
            frameIndex: 2,
            grades: grades,
          );

          final expectedCompound = _referenceCompound(
            outW: 8,
            outH: 8,
            innerBg: midBg,
            outerGrade: _outerGrade,
            steps: [
              _OracleLeafStep(rgba: midSibRgba),
              _OracleNestedStep(
                innerBg: grandBg,
                grade: _midGrade,
                transform2d: _tfParams(translateX: 2.0),
                steps: [
                  _OracleLeafStep(rgba: leaf1Rgba, grade: _leafGradeA),
                  _OracleLeafStep(rgba: leaf2Rgba, grade: _leafGradeB),
                ],
              ),
            ],
          );
          final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
            if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
            (rgba: expectedCompound, opacityQ16: 65536),
          ]);

          expect(pair.preview, orderedEquals(expected));
          expect(sampler.sampledLayerDocs, isNotEmpty);
          for (final d in sampler.sampledLayerDocs) {
            expect(_docHasTransformForClip(d, 'nest-outer'), isFalse);
            expect(_docHasTransformForClip(d, 'nest-inner'), isFalse);
          }
        },
      );
    }
  });

  group('T2: root container scale, rotation, anchor & non-square 8x4 canvas', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T2: root scale=0.5, rotation=90, non-center anchor ($mode)', () async {
        const midBg = <num>[0.1, 0.2, 0.5, 1.0];
        const grandBg = <num>[0.2, 0.7, 0.4, 0.5];
        final grades = <String, Map<String, dynamic>>{
          'nest-outer': _outerGrade,
        };
        final cases = <(String, Map<String, double>)>[
          ('scale 0.5', _tfParams(scaleX: 0.5, scaleY: 0.5)),
          ('rotate +90', _tfParams(rotationDeg: 90.0)),
          (
            'anchor (0,0) scale (2,1)',
            _tfParams(anchorX: 0.0, anchorY: 0.0, scaleX: 2.0, scaleY: 1.0),
          ),
        ];

        for (final (label, tf) in cases) {
          final doc = _transform(
            _base3LevelDoc(multiTrack: multi, midBg: midBg, grandBg: grandBg),
            'nest-outer',
            translateX: tf['translateX']!,
            translateY: tf['translateY']!,
            scaleX: tf['scaleX']!,
            scaleY: tf['scaleY']!,
            rotationDeg: tf['rotationDeg']!,
            anchorX: tf['anchorX']!,
            anchorY: tf['anchorY']!,
          );
          final sampler = _TransformTestSampler(leafFrames);
          final pair = await _renderPair(
            doc: doc,
            sampler: sampler,
            frameIndex: 1,
            grades: grades,
          );
          final expectedCompound = _referenceCompound(
            outW: 8,
            outH: 8,
            innerBg: midBg,
            outerGrade: _outerGrade,
            rootTransform2d: tf,
            steps: [
              _OracleLeafStep(rgba: midSibRgba),
              _OracleNestedStep(
                innerBg: grandBg,
                steps: [
                  _OracleLeafStep(rgba: leaf1Rgba),
                  _OracleLeafStep(rgba: leaf2Rgba),
                ],
              ),
            ],
          );
          final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
            if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
            (rgba: expectedCompound, opacityQ16: 65536),
          ]);
          expect(pair.preview, orderedEquals(expected), reason: label);
        }
      });

      test('T2: non-square 8x4 canvas anchor scaling ($mode)', () async {
        final base8x4 = _solid(8, 4, 25, 50, 90);
        final mid8x4 = _leftHalf(8, 4, 60, 180, 100);
        final l1_8x4 = _topLeftBox(8, 4, 230, 80, 30);
        final l2_8x4 = _rightHalf(8, 4, 40, 140, 220, alpha: 200);
        final frames8x4 = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 4, rgba: base8x4),
          'leaf-mid-sib': (w: 8, h: 4, rgba: mid8x4),
          'leaf-v1': (w: 8, h: 4, rgba: l1_8x4),
          'leaf-v2': (w: 8, h: 4, rgba: l2_8x4),
        };
        final tf = _tfParams(
          anchorX: 0.25,
          anchorY: 0.5,
          scaleX: 0.5,
          scaleY: 0.5,
          translateX: 1.0,
        );
        final doc = _transform(
          _base3LevelDoc(
            multiTrack: multi,
            canvasW: 8,
            canvasH: 4,
            midBg: const [0.1, 0.2, 0.5, 1.0],
            grandBg: const [0.2, 0.7, 0.4, 0.5],
          ),
          'nest-outer',
          anchorX: tf['anchorX']!,
          anchorY: tf['anchorY']!,
          scaleX: tf['scaleX']!,
          scaleY: tf['scaleY']!,
          translateX: tf['translateX']!,
        );
        final sampler = _TransformTestSampler(
          frames8x4,
          fallbackW: 8,
          fallbackH: 4,
        );
        final pair = await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: 1,
          grades: const {'nest-outer': _outerGrade},
        );
        final expectedCompound = _referenceCompound(
          outW: 8,
          outH: 4,
          innerBg: const [0.1, 0.2, 0.5, 1.0],
          outerGrade: _outerGrade,
          rootTransform2d: tf,
          steps: [
            _OracleLeafStep(rgba: mid8x4),
            _OracleNestedStep(
              innerBg: const [0.2, 0.7, 0.4, 0.5],
              steps: [
                _OracleLeafStep(rgba: l1_8x4),
                _OracleLeafStep(rgba: l2_8x4),
              ],
            ),
          ],
        );
        final expected = _rootStack(8, 4, const [0, 0, 0, 1], [
          if (multi) (rgba: base8x4, opacityQ16: 65536),
          (rgba: expectedCompound, opacityQ16: 65536),
        ]);
        expect(pair.preview, orderedEquals(expected));
      });
    }
  });

  group('T3: nested multi-layer composition & leaf transform preservation', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T3: inner translateX=2 + outer scale=0.5 ($mode)', () async {
        var doc = _base3LevelDoc(multiTrack: multi);
        doc = _transform(doc, 'nest-inner', translateX: 2.0);
        doc = _transform(doc, 'nest-outer', scaleX: 0.5, scaleY: 0.5);
        final sampler = _TransformTestSampler(leafFrames);
        final pair = await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: 2,
          grades: const {'nest-outer': _outerGrade},
        );
        final expectedCompound = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0.1, 0.2, 0.5, 1.0],
          outerGrade: _outerGrade,
          rootTransform2d: _tfParams(scaleX: 0.5, scaleY: 0.5),
          steps: [
            _OracleLeafStep(rgba: midSibRgba),
            _OracleNestedStep(
              innerBg: const [0.2, 0.7, 0.4, 0.5],
              transform2d: _tfParams(translateX: 2.0),
              steps: [
                _OracleLeafStep(rgba: leaf1Rgba),
                _OracleLeafStep(rgba: leaf2Rgba),
              ],
            ),
          ],
        );
        final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
          if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
          (rgba: expectedCompound, opacityQ16: 65536),
        ]);
        expect(pair.preview, orderedEquals(expected));
      });

      test('T3: leaf-v2 transform preserved while nest-inner stripped ($mode)', () async {
        var doc = _base3LevelDoc(multiTrack: multi);
        doc = _transform(doc, 'leaf-v2', translateX: 1.0, scaleX: 0.5, scaleY: 0.5);
        doc = _transform(doc, 'nest-inner', translateY: 1.0);
        final sampler = _TransformTestSampler(
          leafFrames,
          applyLeafTransform: true,
        );
        final pair = await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: 2,
          grades: const {'nest-outer': _outerGrade},
        );
        final leaf2Transformed = _referenceTransform2dRgba(
          rgba: leaf2Rgba,
          width: 8,
          height: 8,
          transform2d: _tfParams(translateX: 1.0, scaleX: 0.5, scaleY: 0.5),
        );
        final expectedCompound = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0.1, 0.2, 0.5, 1.0],
          outerGrade: _outerGrade,
          steps: [
            _OracleLeafStep(rgba: midSibRgba),
            _OracleNestedStep(
              innerBg: const [0.2, 0.7, 0.4, 0.5],
              transform2d: _tfParams(translateY: 1.0),
              steps: [
                _OracleLeafStep(rgba: leaf1Rgba),
                _OracleLeafStep(rgba: leaf2Transformed),
              ],
            ),
          ],
        );
        final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
          if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
          (rgba: expectedCompound, opacityQ16: 65536),
        ]);
        expect(pair.preview, orderedEquals(expected));
        var sawLeaf2 = false;
        for (final d in sampler.sampledLayerDocs) {
          expect(_docHasTransformForClip(d, 'nest-inner'), isFalse);
          if (_docHasTransformForClip(d, 'leaf-v2')) sawLeaf2 = true;
        }
        expect(sawLeaf2, isTrue);

        // Leaf-only transform (no container transform) keeps existing isolation
        final leafOnlyDoc = _transform(
          _base3LevelDoc(multiTrack: multi),
          'leaf-v2',
          translateX: 1.0,
        );
        final leafOnlySampler = _TransformTestSampler(
          leafFrames,
          applyLeafTransform: true,
        );
        final leafOnlyPair = await _renderPair(
          doc: leafOnlyDoc,
          sampler: leafOnlySampler,
          frameIndex: 2,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(
          leafOnlySampler.sampledLayerDocs.any(
            (d) => _docHasTransformForClip(d, 'leaf-v2'),
          ),
          isTrue,
        );
        expect(leafOnlyPair.preview.length, 8 * 8 * 4);
      });
    }
  });

  group('T4: keyframes, localTime with sourceRange offset, hold, identity & disabled', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T4: linear & hold keyframes with trimmed outer sourceRange ($mode)', () async {
        // 20 fps so u = 0.25s (frame 5) is exact on frame grid -> tx = 0.5px.
        final docLinear = _transform(
          _base3LevelDoc(
            multiTrack: multi,
            fpsNum: 20,
            fpsDen: 1,
            outerDuration: Q.of(3),
            outerSourceStart: Q.of(1, 4),
          ),
          'nest-inner',
          keyframes: [
            (
              param: 'translateX',
              localTime: Q.of(0),
              value: 0.0,
              interpolation: 'linear',
            ),
            (
              param: 'translateX',
              localTime: Q.of(2),
              value: 4.0,
              interpolation: 'linear',
            ),
          ],
        );
        final docLinearZero = _transform(
          _base3LevelDoc(multiTrack: multi, fpsNum: 20, fpsDen: 1),
          'nest-inner',
          keyframes: [
            (
              param: 'translateX',
              localTime: Q.of(0),
              value: 0.0,
              interpolation: 'linear',
            ),
            (
              param: 'translateX',
              localTime: Q.of(2),
              value: 4.0,
              interpolation: 'linear',
            ),
          ],
        );

        Uint8List expectedForTx(double tx) {
          final c = _referenceCompound(
            outW: 8,
            outH: 8,
            innerBg: const [0.1, 0.2, 0.5, 1.0],
            outerGrade: _outerGrade,
            steps: [
              _OracleLeafStep(rgba: midSibRgba),
              _OracleNestedStep(
                innerBg: const [0.2, 0.7, 0.4, 0.5],
                transform2d: tx == 0.0 ? null : _tfParams(translateX: tx),
                steps: [
                  _OracleLeafStep(rgba: leaf1Rgba),
                  _OracleLeafStep(rgba: leaf2Rgba),
                ],
              ),
            ],
          );
          return _rootStack(8, 8, const [0, 0, 0, 1], [
            if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
            (rgba: c, opacityQ16: 65536),
          ]);
        }

        // Start (u = 0 -> tx = 0)
        final pStart = await _renderPair(
          doc: docLinearZero,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 0,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pStart.preview, orderedEquals(expectedForTx(0.0)));

        // Fractional 0.5px via sourceRange offset (t = 0 -> u1 = 0.25s -> tx = 0.5)
        final pHalf = await _renderPair(
          doc: docLinear,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 0,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pHalf.preview, orderedEquals(expectedForTx(0.5)));

        // End (t = 1.75s -> u1 = 2.0s -> tx = 4.0)
        final pEnd = await _renderPair(
          doc: docLinear,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 35,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pEnd.preview, orderedEquals(expectedForTx(4.0)));

        // Hold interpolation: stays 0 before 2s, jumps to 4 at 2s
        final docHold = _transform(
          _base3LevelDoc(multiTrack: multi, fpsNum: 10, fpsDen: 1),
          'nest-inner',
          keyframes: [
            (
              param: 'translateX',
              localTime: Q.of(0),
              value: 0.0,
              interpolation: 'hold',
            ),
            (
              param: 'translateX',
              localTime: Q.of(2),
              value: 4.0,
              interpolation: 'hold',
            ),
          ],
        );
        final pHoldBefore = await _renderPair(
          doc: docHold,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 10, // 1.0s
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pHoldBefore.preview, orderedEquals(expectedForTx(0.0)));
        final pHoldAt = await _renderPair(
          doc: docHold,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 20, // 2.0s
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pHoldAt.preview, orderedEquals(expectedForTx(4.0)));

        // Identity keyframes == no transform
        final docIdKf = _transform(
          _base3LevelDoc(multiTrack: multi),
          'nest-inner',
          keyframes: [
            (
              param: 'translateX',
              localTime: Q.of(0),
              value: 0.0,
              interpolation: 'linear',
            ),
            (
              param: 'translateX',
              localTime: Q.of(2),
              value: 0.0,
              interpolation: 'linear',
            ),
          ],
        );
        final idKfSampler = _TransformTestSampler(leafFrames);
        final pIdKf = await _renderPair(
          doc: docIdKf,
          sampler: idKfSampler,
          frameIndex: 5,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pIdKf.preview, orderedEquals(expectedForTx(0.0)));
        for (final d in idKfSampler.sampledLayerDocs) {
          expect(_docHasTransformForClip(d, 'nest-inner'), isFalse);
        }

        // Disabled transform == no transform
        final docDisabled = _transform(
          _base3LevelDoc(multiTrack: multi),
          'nest-inner',
          translateX: 3.0,
          enabled: false,
        );
        final pDisabled = await _renderPair(
          doc: docDisabled,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 5,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pDisabled.preview, orderedEquals(expectedForTx(0.0)));
      });
    }
  });

  group('T5: adjustment layers, group opacity & fractional alpha-0 edge hygiene', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T5: grand/mid/root adj + 0.5 opacities + 0.5px translate ($mode)', () async {
        var doc = _base3LevelDoc(
          multiTrack: multi,
          addGrandAdj: true,
          addMidAdj: true,
          addRootAdj: true,
        );
        doc = _transform(doc, 'nest-inner', translateX: 0.5);
        doc = _opacity(doc, 'nest-inner', Q.of(0), 0.5);
        doc = _opacity(doc, 'nest-outer', Q.of(0), 0.5);

        final adjustments = <String, Map<String, dynamic>>{
          'adj-grand': const {'adjustment': true},
          'adj-mid': const {'adjustment': true},
          'adj-root': const {'adjustment': true},
        };
        final grades = <String, Map<String, dynamic>>{
          'nest-outer': _outerGrade,
          'adj-grand': _adjGrandGrade,
          'adj-mid': _adjMidGrade,
          'adj-root': _adjRootGrade,
        };
        final sampler = _TransformTestSampler(leafFrames);
        final pair = await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: 2,
          grades: grades,
          adjustments: adjustments,
        );

        final expectedCompound = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0.1, 0.2, 0.5, 1.0],
          outerGrade: _outerGrade,
          steps: [
            _OracleLeafStep(rgba: midSibRgba),
            _OracleNestedStep(
              innerBg: const [0.2, 0.7, 0.4, 0.5],
              transform2d: _tfParams(translateX: 0.5),
              opacity: 0.5,
              steps: [
                _OracleLeafStep(rgba: leaf1Rgba),
                _OracleLeafStep(rgba: leaf2Rgba),
                _OracleAdjStep(
                  adjCfg: const {'adjustment': true, 'grade': _adjGrandGrade},
                  gradeCfg: _adjGrandGrade,
                  localTimeSec: 0.2,
                ),
              ],
            ),
            _OracleAdjStep(
              adjCfg: const {'adjustment': true, 'grade': _adjMidGrade},
              gradeCfg: _adjMidGrade,
              localTimeSec: 0.2,
            ),
          ],
        );
        final beforeRootAdj = _rootStack(8, 8, const [0, 0, 0, 1], [
          if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
          (rgba: expectedCompound, opacityQ16: _q16(0.5)),
        ]);
        final expected = _oracleApplyAdj(
          below: beforeRootAdj,
          width: 8,
          height: 8,
          adjCfg: const {'adjustment': true, 'grade': _adjRootGrade},
          gradeCfg: _adjRootGrade,
          localTimeSec: 0.2,
          layerOpacity: 1.0,
          preserveZeroAlpha: false,
        );
        expect(pair.preview, orderedEquals(expected));
      });

      test('T5: opaque red next to transparent green has zero green bleed ($mode)', () async {
        final redNextToTransGreen = Uint8List(8 * 8 * 4);
        for (var y = 0; y < 8; y++) {
          for (var x = 0; x < 8; x++) {
            final o = (y * 8 + x) * 4;
            if (x < 4) {
              redNextToTransGreen[o] = 255;
              redNextToTransGreen[o + 1] = 0;
              redNextToTransGreen[o + 2] = 0;
              redNextToTransGreen[o + 3] = 255;
            } else {
              redNextToTransGreen[o] = 0;
              redNextToTransGreen[o + 1] = 255;
              redNextToTransGreen[o + 2] = 0;
              redNextToTransGreen[o + 3] = 0;
            }
          }
        }
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: _solid(8, 8, 0, 0, 0, 0)),
          'leaf-mid-sib': (w: 8, h: 8, rgba: _solid(8, 8, 0, 0, 0, 0)),
          'leaf-v1': (w: 8, h: 8, rgba: redNextToTransGreen),
          'leaf-v2': (w: 8, h: 8, rgba: _solid(8, 8, 0, 0, 0, 0)),
        };
        final doc = _transform(
          _base3LevelDoc(
            multiTrack: multi,
            midBg: const [0, 0, 0, 0],
            grandBg: const [0, 0, 0, 0],
          ),
          'nest-inner',
          translateX: 0.5,
        );
        final pair = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 1,
          grades: const {'nest-outer': {'gain': 0.8}},
        );
        for (var i = 0; i < pair.preview.length; i += 4) {
          expect(pair.preview[i + 1], 0, reason: 'no green bleed at byte $i');
        }
        final refTransformed = _referenceTransform2dRgba(
          rgba: redNextToTransGreen,
          width: 8,
          height: 8,
          transform2d: _tfParams(translateX: 0.5),
        );
        for (var i = 0; i < refTransformed.length; i += 4) {
          if (refTransformed[i + 3] == 0) {
            expect(refTransformed[i], 0);
            expect(refTransformed[i + 1], 0);
            expect(refTransformed[i + 2], 0);
          } else {
            expect(refTransformed[i + 1], 0);
          }
        }
      });
    }
  });

  group('T6: depth-8, DAG reuse, fail-closed errors & identity compatibility', () {
    for (final multi in [false, true]) {
      final mode = multi ? 'multi' : 'single';
      test('T6: depth-8 chain with alternating container translates ($mode)', () async {
        final dur = Q.of(4);
        final seqs = <Map<String, dynamic>>[];
        seqs.add(
          _sequenceJson(
            id: 'sequence-main',
            background: const [0, 0, 0, 1],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              if (multi)
                _videoTrackJson('vt-root-base', 0, 'sequence-main', [
                  _clipJson('root-base', 'vt-root-base', dur: dur),
                ]),
              _videoTrackJson('vt-0', multi ? 1 : 0, 'sequence-main', [
                _clipJson(
                  'c1',
                  'vt-0',
                  dur: dur,
                  sourceKind: 'sequence',
                  sourceId: 'seq-1',
                ),
              ]),
            ],
          ),
        );
        for (var d = 1; d <= 6; d++) {
          seqs.add(
            _sequenceJson(
              id: 'seq-$d',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-$d', 0, 'seq-$d', [
                  _clipJson(
                    'c${d + 1}',
                    'vt-$d',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-${d + 1}',
                  ),
                ]),
              ],
            ),
          );
        }
        seqs.add(
          _sequenceJson(
            id: 'seq-7',
            background: const [0.2, 0.3, 0.6, 0.5],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-7', 0, 'seq-7', [
                _clipJson('leaf-d8', 'vt-7', dur: dur),
              ]),
            ],
          ),
        );
        var doc = _buildMultiSeqDoc(sequences: seqs);
        doc = _transform(doc, 'c1', translateX: 1.0);
        doc = _transform(doc, 'c2', translateY: 1.0);
        doc = _transform(doc, 'c3', translateX: 1.0);
        doc = _transform(doc, 'c4', translateY: 1.0);

        final d8Leaf = _topLeftBox(8, 8, 240, 120, 40);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: rootBaseRgba),
          'leaf-d8': (w: 8, h: 8, rgba: d8Leaf),
        };
        final sampler = _TransformTestSampler(frames);
        final pair = await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: 1,
          grades: const {'c1': _outerGrade},
        );

        _OracleStep innerStep = _OracleNestedStep(
          innerBg: const [0.2, 0.3, 0.6, 0.5],
          steps: [_OracleLeafStep(rgba: d8Leaf)],
        );
        for (var d = 6; d >= 2; d--) {
          final tf = d == 4
              ? _tfParams(translateY: 1.0)
              : d == 3
                  ? _tfParams(translateX: 1.0)
                  : d == 2
                      ? _tfParams(translateY: 1.0)
                      : null;
          innerStep = _OracleNestedStep(
            innerBg: const [0, 0, 0, 0],
            transform2d: tf,
            steps: [innerStep],
          );
        }
        final expectedCompound = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 0],
          outerGrade: _outerGrade,
          rootTransform2d: _tfParams(translateX: 1.0),
          steps: [innerStep],
        );
        final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
          if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
          (rgba: expectedCompound, opacityQ16: 65536),
        ]);
        expect(pair.preview, orderedEquals(expected));
      });

      test('T6: DAG shared child sequence uses each container own transform ($mode)', () async {
        final dur = Q.of(4);
        var doc = _buildMultiSeqDoc(
          sequences: [
            _sequenceJson(
              id: 'sequence-main',
              background: const [0, 0, 0, 1],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                if (multi)
                  _videoTrackJson('vt-root-base', 0, 'sequence-main', [
                    _clipJson('root-base', 'vt-root-base', dur: dur),
                  ]),
                _videoTrackJson('vt-root-nest', multi ? 1 : 0, 'sequence-main', [
                  _clipJson(
                    'nest-outer',
                    'vt-root-nest',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-mid',
                  ),
                ]),
              ],
            ),
            _sequenceJson(
              id: 'seq-mid',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-mid-a', 0, 'seq-mid', [
                  _clipJson(
                    'nest-a',
                    'vt-mid-a',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-shared',
                  ),
                ]),
                _videoTrackJson('vt-mid-b', 1, 'seq-mid', [
                  _clipJson(
                    'nest-b',
                    'vt-mid-b',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-shared',
                  ),
                ]),
              ],
            ),
            _sequenceJson(
              id: 'seq-shared',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-sh-0', 0, 'seq-shared', [
                  _clipJson('leaf-shared', 'vt-sh-0', dur: dur),
                ]),
              ],
            ),
          ],
        );
        doc = _transform(doc, 'nest-a', translateX: 1.0);
        doc = _transform(doc, 'nest-b', translateY: 2.0);
        final sharedLeaf = _topLeftBox(8, 8, 210, 60, 140);
        final frames = <String, ({int w, int h, Uint8List rgba})>{
          'root-base': (w: 8, h: 8, rgba: rootBaseRgba),
          'leaf-shared': (w: 8, h: 8, rgba: sharedLeaf),
        };
        final pair = await _renderPair(
          doc: doc,
          sampler: _TransformTestSampler(frames),
          frameIndex: 1,
          grades: const {'nest-outer': _outerGrade},
        );
        final expectedCompound = _referenceCompound(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 0],
          outerGrade: _outerGrade,
          steps: [
            _OracleNestedStep(
              innerBg: const [0, 0, 0, 0],
              transform2d: _tfParams(translateX: 1.0),
              steps: [_OracleLeafStep(rgba: sharedLeaf)],
            ),
            _OracleNestedStep(
              innerBg: const [0, 0, 0, 0],
              transform2d: _tfParams(translateY: 2.0),
              steps: [_OracleLeafStep(rgba: sharedLeaf)],
            ),
          ],
        );
        final expected = _rootStack(8, 8, const [0, 0, 0, 1], [
          if (multi) (rgba: rootBaseRgba, opacityQ16: 65536),
          (rgba: expectedCompound, opacityQ16: 65536),
        ]);
        expect(pair.preview, orderedEquals(expected));
      });

      test('T6: fail-closed 0-sample errors & identity compatibility ($mode)', () async {
        Future<void> expectZeroSampleError({
          required ProjectDocument doc,
          required Object expectedCode,
          Map<String, Map<String, dynamic>>? grades,
          Map<String, Map<String, dynamic>>? masks,
          Map<String, dynamic>? fixedProjectJson,
        }) async {
          final sampler = _TransformTestSampler(leafFrames);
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
                  fixedProjectJson: fixedProjectJson,
                ),
                deliveryFrameIndex: 1,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            ),
            throwsA(
              isA<StudioException>().having((e) => e.code, 'code', expectedCode),
            ),
          );
          expect(sampler.totalCalls, 0);
        }

        // 1. Keyframe not on frame grid (10fps, localTime = 1/3s)
        await expectZeroSampleError(
          doc: _transform(
            _base3LevelDoc(multiTrack: multi),
            'nest-inner',
            keyframes: [
              (
                param: 'translateX',
                localTime: Q.of(1, 3),
                value: 2.0,
                interpolation: 'linear',
              ),
            ],
          ),
          expectedCode: 'KEYFRAME_NOT_ON_FRAME',
          grades: const {'nest-outer': _outerGrade},
        );

        // 2. Container shifted completely off-canvas with invalid LUT
        await expectZeroSampleError(
          doc: _transform(
            _base3LevelDoc(multiTrack: multi),
            'nest-inner',
            translateX: 20.0,
          ),
          expectedCode: 'CLIP_COLOR_GRADE_LUT_INVALID',
          grades: const {'nest-inner': _badLutGrade},
        );

        // 3. Container with motionMask now renders (PEC 2-c3-b1)
        {
          final maskDoc = _transform(
            _base3LevelDoc(multiTrack: multi),
            'nest-inner',
            translateX: 1.0,
          );
          final maskFrames = <String, ({int w, int h, Uint8List rgba})>{
            'root-base': (w: 8, h: 8, rgba: _solid(8, 8, 90, 80, 70)),
            'leaf-mid-sib': (w: 8, h: 8, rgba: _solid(8, 8, 40, 60, 200)),
            'leaf-v1': (w: 8, h: 8, rgba: _solid(8, 8, 30, 160, 50)),
            'leaf-v2': (w: 8, h: 8, rgba: _solid(8, 8, 220, 40, 30)),
          };
          final unmasked = await _renderPair(
            doc: maskDoc,
            sampler: _TransformTestSampler(maskFrames),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
          );
          final masked = await _renderPair(
            doc: maskDoc,
            sampler: _TransformTestSampler(maskFrames),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
            masks: const {'nest-inner': {'mask': 'circle'}},
          );
          expect(masked.preview, isNot(orderedEquals(unmasked.preview)));
        }

        // 4. Historical snapshot pin still refused
        final pinJson = _base3LevelDoc(multiTrack: multi).toJson();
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
          doc: _base3LevelDoc(multiTrack: multi),
          fixedProjectJson: pinJson,
          expectedCode: anyOf(
            'UNSUPPORTED_EDIT_TECHNIQUE',
            'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED',
            'RESOURCE_BYTES_MISSING',
            'SOURCE_VERSION_MISSING',
          ),
          grades: const {'nest-outer': _outerGrade},
        );

        // 5. Compatibility: no transform == static identity == anchor-only identity
        final docNone = _base3LevelDoc(multiTrack: multi);
        final docStaticId = _transform(docNone, 'nest-inner');
        final docAnchorId = _transform(
          docNone,
          'nest-inner',
          anchorX: 0.1,
          anchorY: 0.9,
          rotationDeg: 360.0,
        );
        final pNone = await _renderPair(
          doc: docNone,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 1,
          grades: const {'nest-outer': _outerGrade},
        );
        final pStatic = await _renderPair(
          doc: docStaticId,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 1,
          grades: const {'nest-outer': _outerGrade},
        );
        final pAnchor = await _renderPair(
          doc: docAnchorId,
          sampler: _TransformTestSampler(leafFrames),
          frameIndex: 1,
          grades: const {'nest-outer': _outerGrade},
        );
        expect(pStatic.preview, orderedEquals(pNone.preview));
        expect(pAnchor.preview, orderedEquals(pNone.preview));
      });
    }
  });

  group('T7: undo/redo statelessness & fixedProjectJson export freeze', () {
    test('T7: A -> B -> A -> B byte-for-byte + frozen B while live switches to A', () async {
      final docA = _base3LevelDoc(multiTrack: true);
      final docB = _transform(
        _transform(docA, 'nest-outer', scaleX: 0.5, scaleY: 0.5),
        'nest-inner',
        keyframes: [
          (
            param: 'translateX',
            localTime: Q.of(0),
            value: 0.0,
            interpolation: 'linear',
          ),
          (
            param: 'translateX',
            localTime: Q.of(2),
            value: 4.0,
            interpolation: 'linear',
          ),
        ],
      );

      var liveDoc = docA;
      final sampler = _TransformTestSampler(leafFrames);
      final src = S1NativeCpuFrameSource(
        liveDocument: () => liveDoc,
        previewDocumentAt: sampler.preview,
        previewLayerDocumentAt: sampler.layer,
      );

      Future<Uint8List> render({Map<String, dynamic>? fixedJson}) async {
        final out = await src(
          ProgramCompositorInput(
            snapshot: _snapshot(
              grades: const {'nest-outer': _outerGrade},
              fixedProjectJson: fixedJson,
            ),
            deliveryFrameIndex: 10, // 1.0s
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        return out.rgba;
      }

      liveDoc = docA;
      final a1 = await render();
      liveDoc = docB;
      final b1 = await render();
      liveDoc = docA;
      final a2 = await render();
      liveDoc = docB;
      final b2 = await render();

      expect(a2, orderedEquals(a1));
      expect(b2, orderedEquals(b1));
      expect(a1, isNot(orderedEquals(b1)));

      // Export frozen to B while live switches to A
      final frozenBJson = docB.toJson();
      liveDoc = docA;
      final exportedB = await render(fixedJson: frozenBJson);
      final previewA = await render();
      expect(exportedB, orderedEquals(b1));
      expect(previewA, orderedEquals(a1));
    });
  });
}
